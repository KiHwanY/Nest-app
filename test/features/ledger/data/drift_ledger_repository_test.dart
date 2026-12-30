import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/ledger/data/drift_ledger_repository.dart';
import 'package:nest/features/ledger/domain/ledger_category.dart';
import 'package:nest/features/ledger/domain/ledger_date.dart';
import 'package:nest/features/ledger/domain/ledger_entry.dart';
import 'package:nest/features/ledger/domain/ledger_input.dart';
import 'package:nest/features/ledger/domain/ledger_repository.dart';
import 'package:nest/features/ledger/domain/settlement.dart';

import '../../../support/fake_clock.dart';
import '../../../support/test_database.dart';

void main() {
  late AppDatabase database;
  late DriftLedgerRepository home;
  late DriftLedgerRepository office;

  LedgerDate date(String text) => LedgerDate.tryParse(text)!;
  ExpenseInput expense(
    int amount, {
    String? title = '치킨',
    String on = '2026-12-24',
    String paidBy = 'a',
    Map<String, int>? shares,
    LedgerCategory category = LedgerCategory.dining,
  }) => ExpenseInput(
    amount: amount,
    title: title,
    category: category,
    spentOn: date(on),
    paidBy: paidBy,
    shares: shares ?? {'a': amount},
  );

  Future<void> run(String sql) => database.customStatement(sql);

  setUp(() async {
    database = await openTestDatabase(createTemporaryDatabasePath());
    addTearDown(database.close);
    await run(
      'INSERT INTO sync_owner (id, account_id, is_suspended) '
      "VALUES ('owner', 'me', 0)",
    );
    for (final id in ['home', 'office']) {
      await run("INSERT INTO groups (id, name) VALUES ('$id', '$id')");
    }
    DriftLedgerRepository ledger(String groupId) => DriftLedgerRepository(
      database,
      UuidV7IdGenerator(),
      FakeClock(),
      groupId: groupId,
    );
    home = ledger('home');
    office = ledger('office');
  });

  /// 업로드 큐에 쌓인 가계부 변경.
  Future<List<Map<String, Object?>>> queue() async => [
    for (final row
        in await database
            .customSelect('SELECT data FROM ps_crud ORDER BY id')
            .get())
      if (jsonDecode(row.read<String>('data'))
          case {'type': 'ledger_entries'} && final Map<String, Object?> change)
        change,
  ];

  Future<LedgerEntry> only() async =>
      (await home.watchMonth(const LedgerMonth(2026, 12)).first).single;

  test('추가하면 모든 값이 저장되고 변경 1건이 쌓인다', () async {
    final id = await home.addExpense(
      expense(10000, shares: {'b': 4000, 'a': 6000}),
    );
    final entry = await only();
    expect(entry.id, id);
    expect((entry.kind, entry.amount), (LedgerKind.expense, 10000));
    expect((entry.title, entry.category), ('치킨', LedgerCategory.dining));
    expect(entry.spentOn, date('2026-12-24'));
    expect((entry.paidBy, entry.createdBy), ('a', 'me'));
    expect(entry.shares, {'a': 6000, 'b': 4000});
    expect(entry.revision, isNot(id));
    expect(await home.find(id), entry);
    expect((await queue()).single['op'], 'PUT');
  });

  test('달별로 최근 날짜가 먼저, 같은 날은 나중에 적은 것이 먼저다', () async {
    for (final (title, on) in [
      ('가', '2026-12-01'),
      ('나', '2026-12-31'),
      ('다', '2026-12-31'),
      ('라', '2026-11-30'),
      ('마', '2027-01-01'),
    ]) {
      await home.addExpense(expense(10, title: title, on: on));
    }
    await office.addExpense(expense(10, title: '남의 것'));
    Future<List<String?>> titles(int year, int month) async => [
      for (final entry in await home.watchMonth(LedgerMonth(year, month)).first)
        entry.title,
    ];
    expect(await titles(2026, 12), ['다', '나', '가']);
    expect(await titles(2026, 11), ['라']);
    expect(await titles(2027, 1), ['마']);
    expect(await titles(2026, 1), isEmpty);
  });

  test('잔액은 지운 것과 다른 그룹을 빼고, 0 인 사람은 빠진다', () async {
    final a = await home.addExpense(
      expense(10000, shares: {'a': 3334, 'b': 3333, 'c': 3333}),
    );
    await home.addExpense(
      expense(25000, paidBy: 'b', shares: {'a': 8333, 'b': 8334, 'c': 8333}),
    );
    await home.addExpense(
      expense(7000, paidBy: 'c', shares: {'a': 3500, 'c': 3500}),
    );
    await office.addExpense(expense(99, shares: {'b': 99}));
    final deleted = await home.addExpense(expense(5, shares: {'b': 5}));
    await home.softDelete(deleted);

    final balances = await home.watchBalances().first;
    expect(balances, {'a': -5167, 'b': 13333, 'c': -8166});
    final transfers = suggestTransfers(balances);
    await home.recordTransfer(transfers.first, date('2026-12-25'));
    expect(await home.watchBalances().first, {'a': -5167, 'b': 5167});

    // 고치면 화면이 다시 계산된다.
    final next = home.watchBalances().skip(1).first;
    await home.softDelete(a);
    expect(await next, {'a': -11833, 'b': 8500, 'c': 3333});
  });

  test('송금은 몫이 받은 사람 전액이고 고칠 수 없다', () async {
    const transfer = Transfer(from: 'c', to: 'b', amount: 8166);
    final day = date('2026-12-25');
    expect(await home.hasSameTransfer(transfer, day), isFalse);
    final id = await home.recordTransfer(transfer, day);
    final entry = (await home.watchTransfers().first).single;
    expect((entry.id, entry.kind), (id, LedgerKind.transfer));
    expect(entry.paidBy, 'c');
    expect(entry.shares, {'b': 8166});
    final put = (await queue()).single['data']! as Map<String, Object?>;
    expect((put['title'], put['category']), (null, null));

    expect(await home.hasSameTransfer(transfer, day), isTrue);
    for (final (other, on) in [
      (const Transfer(from: 'c', to: 'a', amount: 8166), day),
      (const Transfer(from: 'b', to: 'c', amount: 8166), day),
      (const Transfer(from: 'c', to: 'b', amount: 1), day),
      (transfer, date('2026-12-26')),
    ]) {
      expect(await home.hasSameTransfer(other, on), isFalse);
    }
    await expectLater(
      home.editExpense(id, expense(1), base: entry),
      throwsA(isA<LedgerEntryNotFoundException>()),
    );
    for (final wrong in [
      const Transfer(from: 'a', to: 'a', amount: 1),
      const Transfer(from: 'a', to: 'b', amount: 0),
      const Transfer(from: 'a', to: 'b', amount: 1000000000),
    ]) {
      expect(() => home.recordTransfer(wrong, day), throwsArgumentError);
    }
    await home.softDelete(id);
    expect(await home.hasSameTransfer(transfer, day), isFalse);
  });

  group('수정', () {
    late String id;
    late LedgerEntry base;

    setUp(() async {
      id = await home.addExpense(expense(10000));
      base = await only();
    });

    Future<Map<String, Object?>> lastChange() async =>
        (await queue()).last['data']! as Map<String, Object?>;

    test('돈 묶음은 새 revision 과 함께 한 번에 쓰고 이전 revision 을 보낸다', () async {
      await home.editExpense(
        id,
        expense(12000, shares: {'a': 6000, 'b': 6000}),
        base: base,
      );
      final first = await only();
      expect(first.amount, 12000);
      expect(first.shares, {'a': 6000, 'b': 6000});
      expect(first.revision, isNot(base.revision));
      expect((await lastChange()).keys, {'amount', 'shares', 'revision'});
      expect((await queue()).last['old'], {'revision': base.revision});

      // 이어서 고치면 첫 번째 수정의 revision 이 이전 값이다.
      await home.editExpense(id, expense(13000), base: first);
      expect((await queue()).last['old'], {'revision': first.revision});
      expect(await queue(), hasLength(3));
    });

    test('바뀐 것이 없으면 쓰지 않고, 내용만 바꾸면 revision 은 그대로다', () async {
      await home.editExpense(id, expense(10000), base: base);
      expect(await queue(), hasLength(1));

      await home.editExpense(
        id,
        expense(10000, title: null, on: '2026-12-23'),
        base: base,
      );
      final entry = await only();
      expect((entry.title, entry.spentOn.value), (null, '2026-12-23'));
      expect(entry.revision, base.revision);
      expect((await lastChange()).keys, {'title', 'spent_on'});
    });

    test('화면을 연 사이 금액이 바뀌었으면 금액은 저장하지 않는다', () async {
      await home.editExpense(id, expense(15000), base: base);
      final writes = await queue();

      await expectLater(
        home.editExpense(id, expense(12000, title: '피자'), base: base),
        throwsA(
          isA<LedgerEntryChangedException>().having(
            (e) => e.current.amount,
            'current',
            15000,
          ),
        ),
      );
      expect(await queue(), writes);

      // 내용만 고친 것은 그대로 저장하고 새 금액을 덮지 않는다.
      await home.editExpense(id, expense(10000, title: '피자'), base: base);
      final entry = await only();
      expect((entry.amount, entry.title), (15000, '피자'));

      // 둘이 같은 금액으로 고쳤으면 충돌이 아니다.
      await home.editExpense(id, expense(15000), base: base);
      expect((await only()).amount, 15000);

      // 새 값을 기준으로 다시 저장할 수 있다.
      await home.editExpense(id, expense(12000), base: await only());
      expect((await only()).amount, 12000);
    });

    test('모르는 카테고리는 건드리지 않으면 남는다', () async {
      await run("UPDATE ledger_entries SET category = 'pets'");
      final seen = await only();
      expect(seen.category, LedgerCategory.other);
      await home.editExpense(
        id,
        expense(10000, title: '사료', category: seen.category),
        base: seen,
      );
      final row = await database
          .customSelect('SELECT title, category FROM ledger_entries')
          .getSingle();
      expect(row.data, {'title': '사료', 'category': 'pets'});
    });

    test('지웠다가 되살리고, 같은 상태로는 쓰지 않는다', () async {
      await home.softDelete(id);
      await home.softDelete(id);
      expect(await home.find(id), isNull);
      expect(await queue(), hasLength(2));
      await expectLater(
        home.editExpense(id, expense(1), base: base),
        throwsA(isA<LedgerEntryNotFoundException>()),
      );
      await office.restore(id);
      expect(await home.find(id), isNull);
      await home.restore(id);
      await home.restore(id);
      expect(await only(), base);
      expect(await queue(), hasLength(3));
    });

    test('다른 그룹의 가계부로는 보거나 고칠 수 없다', () async {
      expect(await office.find(id), isNull);
      await expectLater(
        office.editExpense(id, expense(1), base: base),
        throwsA(isA<LedgerEntryNotFoundException>()),
      );
      await office.softDelete(id);
      expect(await only(), base);
    });

    for (final (name, sql) in [
      ('그룹이 사라지면', "DELETE FROM groups WHERE id = 'home'"),
      ('세션을 끝내는 중이면', 'UPDATE sync_owner SET is_suspended = 1'),
    ]) {
      test('$name 모든 쓰기를 거부하고 큐에 남기지 않는다', () async {
        await run(sql);
        final writes = await queue();
        const transfer = Transfer(from: 'a', to: 'b', amount: 1);
        for (final write in <Future<void> Function()>[
          () => home.addExpense(expense(1)),
          () => home.editExpense(id, expense(1), base: base),
          () => home.recordTransfer(transfer, base.spentOn),
          () => home.softDelete(id),
          () => home.restore(id),
        ]) {
          await expectLater(write(), throwsA(isA<LedgerGoneException>()));
        }
        expect(await queue(), writes);
      });
    }
  });

  test('필수값이 빠지거나 모르는 형식인 행은 빼고 보인다', () async {
    await home.addExpense(expense(10000, shares: {'b': 10000}));
    const columns =
        'id, group_id, kind, amount, spent_on, paid_by, shares, revision, '
        'created_by, updated_at';
    for (final values in [
      "'1','home','expense',NULL,'2026-12-24','a','{}','r','a','2026-12-24'",
      "'2','home','expense',5,'2026-12-24','a',NULL,'r','a','2026-12-24'",
      "'3','home','expense',5,'2026-12-24','a','[5]','r','a','2026-12-24'",
      "'4','home','expense',5,'2026-12-24','a','{','r','a','2026-12-24'",
      "'5','home','gift',5,'2026-12-24','c','{\"d\":5}','r','a','2026-12-24'",
    ]) {
      await run('INSERT INTO ledger_entries ($columns) VALUES ($values)');
    }
    expect((await only()).amount, 10000);
    // 모르는 종류(5)는 목록에서만 빠지고 돈은 더한다.
    expect(await home.watchBalances().first, {
      'a': 10000,
      'b': -10000,
      'c': 5,
      'd': -5,
    });
  });
}
