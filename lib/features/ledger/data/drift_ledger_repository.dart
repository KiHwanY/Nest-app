import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/db/group_guard.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/core/time/clock.dart';
import 'package:nest/features/ledger/data/ledger_balances.dart';
import 'package:nest/features/ledger/data/ledger_entry_mapper.dart';
import 'package:nest/features/ledger/domain/ledger_date.dart';
import 'package:nest/features/ledger/domain/ledger_entry.dart';
import 'package:nest/features/ledger/domain/ledger_input.dart';
import 'package:nest/features/ledger/domain/ledger_repository.dart';
import 'package:nest/features/ledger/domain/money.dart';
import 'package:nest/features/ledger/domain/settlement.dart';

final class DriftLedgerRepository implements LedgerRepository {
  const new(
    this._database,
    this._idGenerator,
    this._clock, {
    required this.groupId,
  });

  final AppDatabase _database;
  final IdGenerator _idGenerator;
  final Clock _clock;
  final String groupId;

  $LedgerEntriesTable get _table => _database.ledgerEntries;

  @override
  Stream<List<LedgerEntry>> watchMonth(LedgerMonth month) =>
      _watch((t) => t.spentOn.like('${month.prefix}%'));

  @override
  Stream<List<LedgerEntry>> watchTransfers() =>
      _watch((t) => t.kind.equals(LedgerKind.transfer.name));

  Stream<List<LedgerEntry>> _watch(
    Expression<bool> Function($LedgerEntriesTable t) filter,
  ) =>
      (_live(filter)..orderBy([
            (t) => OrderingTerm.desc(t.spentOn),
            (t) => OrderingTerm.desc(t.id),
          ]))
          .watch()
          .map((rows) => rows.map(toLedgerEntry).nonNulls.toList());

  SimpleSelectStatement<$LedgerEntriesTable, LedgerEntryRow> _live(
    Expression<bool> Function($LedgerEntriesTable t) filter,
  ) => _database.select(_table)
    ..where(
      (t) =>
          t.groupId.equals(groupId) &
          t.deletedAt.isNull() &
          hasRequiredValues(t) &
          filter(t),
    );

  @override
  Stream<Map<String, int>> watchBalances() =>
      watchLedgerBalances(_database, groupId);

  @override
  Future<LedgerEntry?> find(String id) async {
    final row = await _live((t) => t.id.equals(id)).getSingleOrNull();
    return row == null ? null : toLedgerEntry(row);
  }

  @override
  Future<String> addExpense(ExpenseInput input) => _write(
    () => _insert(
      kind: LedgerKind.expense,
      amount: input.amount,
      title: input.title,
      category: input.category.name,
      spentOn: input.spentOn,
      paidBy: input.paidBy,
      shares: input.shares,
    ),
  );

  @override
  Future<String> recordTransfer(Transfer transfer, LedgerDate date) {
    if (transfer.from == transfer.to ||
        transfer.amount < 1 ||
        transfer.amount > maxWon) {
      throw ArgumentError('보낼 수 없는 송금');
    }
    return _write(
      () => _insert(
        kind: LedgerKind.transfer,
        amount: transfer.amount,
        spentOn: date,
        paidBy: transfer.from,
        shares: {transfer.to: transfer.amount},
      ),
    );
  }

  Future<String> _insert({
    required LedgerKind kind,
    required int amount,
    required LedgerDate spentOn,
    required String paidBy,
    required Map<String, int> shares,
    String? title,
    String? category,
  }) async {
    final me = (await _database.sync.watchState().first).ownerId;
    if (me == null) throw const LedgerGoneException();
    final id = _idGenerator.newId();
    await _database
        .into(_table)
        .insert(
          LedgerEntriesCompanion.insert(
            id: id,
            groupId: groupId,
            kind: kind.name,
            amount: amount,
            title: Value(title),
            category: Value(category),
            spentOn: spentOn.value,
            paidBy: paidBy,
            shares: jsonEncode(shares),
            revision: _idGenerator.newId(),
            // 서버도 보낸 사람으로 정한다. 올라가기 전의 화면에만 쓰인다.
            createdBy: me,
            updatedAt: _clock.nowUtc(),
          ),
        );
    return id;
  }

  @override
  Future<void> editExpense(
    String id,
    ExpenseInput input, {
    required LedgerEntry base,
  }) => _write(() async {
    final now = await find(id);
    if (now == null || now.kind != LedgerKind.expense) {
      throw const LedgerEntryNotFoundException();
    }
    final isMoneyEdited = !_hasMoneyOf(input, base) && !_hasMoneyOf(input, now);
    if (isMoneyEdited && now.revision != base.revision) {
      throw LedgerEntryChangedException(now);
    }
    Value<T> changed<T>(T value, {required T seen, required T current}) =>
        value == seen || value == current ? const Value.absent() : Value(value);
    final values = LedgerEntriesCompanion(
      title: changed(input.title, seen: base.title, current: now.title),
      category: changed(
        input.category.name,
        seen: base.category.name,
        current: now.category.name,
      ),
      spentOn: changed(
        input.spentOn.value,
        seen: base.spentOn.value,
        current: now.spentOn.value,
      ),
      // 셋이 어긋나지 않게 항상 함께 쓴다.
      amount: isMoneyEdited ? Value(input.amount) : const Value.absent(),
      paidBy: isMoneyEdited ? Value(input.paidBy) : const Value.absent(),
      shares: isMoneyEdited
          ? Value(jsonEncode(input.shares))
          : const Value.absent(),
      revision: isMoneyEdited
          ? Value(_idGenerator.newId())
          : const Value.absent(),
    );
    if (values.toColumns(false).isEmpty) return;
    await (_database.update(_table)..where((t) => t.id.equals(id))).write(
      values.copyWith(updatedAt: Value(_clock.nowUtc())),
    );
  });

  static bool _hasMoneyOf(ExpenseInput input, LedgerEntry entry) =>
      input.amount == entry.amount &&
      input.paidBy == entry.paidBy &&
      mapEquals(input.shares, entry.shares);

  @override
  Future<bool> hasSameTransfer(Transfer transfer, LedgerDate date) async {
    final rows = await _live(
      (t) =>
          t.kind.equals(LedgerKind.transfer.name) &
          t.amount.equals(transfer.amount) &
          t.paidBy.equals(transfer.from) &
          t.spentOn.equals(date.value),
    ).get();
    return rows
        .map(toLedgerEntry)
        .nonNulls
        .any((entry) => entry.shares.containsKey(transfer.to));
  }

  @override
  Future<void> softDelete(String id) => _setDeleted(id, deleted: true);

  @override
  Future<void> restore(String id) => _setDeleted(id, deleted: false);

  /// 이미 원하는 상태이면 조건에서 빠져 큐에 아무것도 쌓이지 않는다.
  Future<void> _setDeleted(String id, {required bool deleted}) =>
      _write(() async {
        final now = _clock.nowUtc();
        final statement = _database.update(_table)
          ..where(
            (t) =>
                t.groupId.equals(groupId) &
                t.id.equals(id) &
                (deleted ? t.deletedAt.isNull() : t.deletedAt.isNotNull()),
          );
        await statement.write(
          LedgerEntriesCompanion(
            deletedAt: Value(deleted ? now : null),
            updatedAt: Value(now),
          ),
        );
      });

  /// 그룹이 아직 있는지 확인하고 [action] 을 한 트랜잭션으로 실행한다.
  Future<R> _write<R>(Future<R> Function() action) =>
      _database.transaction(() async {
        if (!await canWriteToGroup(_database, groupId)) {
          throw const LedgerGoneException();
        }
        return await action();
      });
}
