import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/ledger/domain/ledger_date.dart';
import 'package:nest/features/ledger/domain/ledger_entry.dart';
import 'package:nest/features/ledger/domain/ledger_input.dart';
import 'package:nest/features/ledger/domain/settlement.dart';
import 'package:nest/features/ledger/domain/split.dart';
import 'package:nest/sync/sync_engine.dart';

import 'backend.dart';
import 'device.dart';

/// 앱을 거치지 않고 가계부 RPC 를 직접 부른다.
Future<Reply> changeLedger(
  TestUser user,
  String op,
  String id,
  Map<String, Object?> data, {
  String? as,
  Map<String, Object?>? previous,
}) => user.rpc('apply_ledger_changes', {
  'user_id': as ?? user.id,
  'changes': [
    {'op': op, 'id': id, 'data': data, 'previous': ?previous},
  ],
});

/// 변경 하나의 결과. 거부됐으면 이유.
Object? outcomeOf(Reply reply) {
  final result = reply.rows.single! as Map<String, Object?>;
  return result['reason'] ?? result['status'];
}

/// [payer] 가 낸 10,000원짜리 지출. 앱처럼 몫을 글자로 보낸다.
Map<String, Object?> expenseData(
  String groupId,
  TestUser payer, {
  Map<String, int>? shares,
  String title = '비밀 지출',
}) => {
  'group_id': groupId,
  'kind': 'expense',
  'amount': 10000,
  'title': title,
  'category': 'groceries',
  'spent_on': '2026-12-24',
  'paid_by': payer.id,
  'shares': jsonEncode(shares ?? {payer.id: 10000}),
  'revision': newUuid(),
};

Map<String, Object?> transferData(String groupId, TestUser from, TestUser to) =>
    {
      ...expenseData(groupId, from, shares: {to.id: 10000}),
      'kind': 'transfer',
      'title': null,
      'category': null,
    };

final LedgerDate christmasEve = LedgerDate.tryParse('2026-12-24')!;

/// 화면만 없는 가계부 조작.
extension DeviceLedger on Device {
  /// [people] 이 똑같이 나누는 지출.
  Future<String> spend(
    String groupId,
    int amount, {
    required String paidBy,
    required Set<String> people,
    String? title,
  }) => ledger(groupId)
      .addExpense(evenly(amount, paidBy: paidBy, people: people, title: title));

  /// 화면을 열어 지금 값을 본 뒤 달라진 것만 고친다.
  Future<void> revise(
    String groupId,
    String id, {
    int? amount,
    String? title,
    LedgerDate? spentOn,
    Set<String>? people,
  }) async {
    final base = (await ledger(groupId).find(id))!;
    final isMoneyEdited = amount != null || people != null;
    await ledger(groupId).editExpense(
      id,
      ExpenseInput(
        amount: amount ?? base.amount,
        title: title ?? base.title,
        category: base.category,
        spentOn: spentOn ?? base.spentOn,
        paidBy: base.paidBy,
        shares: isMoneyEdited
            ? splitEvenly(
                amount ?? base.amount,
                people: people ?? base.shares.keys.toSet(),
                paidBy: base.paidBy,
              )
            : base.shares,
      ),
      base: base,
    );
  }

  Future<LedgerEntry?> entry(String groupId, String id) =>
      ledger(groupId).find(id);

  Future<Map<String, int>> balances(String groupId) =>
      ledger(groupId).watchBalances().first;

  Future<List<Transfer>> suggestions(String groupId) async =>
      suggestTransfers(await balances(groupId));

  Future<List<SyncRejection>> rejections() => engine.watchRejections().first;

  Future<void> waitForUpload() =>
      waitUntil(() async => await engine.pendingRecords() == 0);
}

ExpenseInput evenly(
  int amount, {
  required String paidBy,
  required Set<String> people,
  String? title,
}) => ExpenseInput(
  amount: amount,
  title: title,
  spentOn: christmasEve,
  paidBy: paidBy,
  shares: splitEvenly(amount, people: people, paidBy: paidBy),
);

/// 두 기기가 같은 정산을 보이고 모든 행의 몫의 합이 금액과 같은지 확인한다.
Future<void> expectSameSettlement(Device a, Device b, String groupId) async {
  expect(await b.balances(groupId), await a.balances(groupId));
  expect(await b.suggestions(groupId), await a.suggestions(groupId));
  for (final row in await a.rows('ledger_entries')) {
    final shares = jsonDecode(row['shares']! as String) as Map<String, Object?>;
    final sum = shares.values.fold(0, (sum, won) => sum + (won! as int));
    expect(sum, row['amount'], reason: '$row');
  }
}
