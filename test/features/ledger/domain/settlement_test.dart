import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/ledger/domain/settlement.dart';
import 'package:nest/features/ledger/domain/split.dart';

typedef _Expense = ({String paidBy, int amount, Map<String, int> shares});

Map<String, int> _balances(Iterable<_Expense> expenses) {
  final result = <String, int>{};
  void add(String person, int won) =>
      result[person] = (result[person] ?? 0) + won;
  for (final expense in expenses) {
    add(expense.paidBy, expense.amount);
    expense.shares.forEach((person, won) => add(person, -won));
  }
  return result;
}

_Expense _even(int amount, String paidBy, String people) => (
  paidBy: paidBy,
  amount: amount,
  shares: splitEvenly(amount, people: people.split('').toSet(), paidBy: paidBy),
);

_Expense _paid(Transfer transfer) => (
  paidBy: transfer.from,
  amount: transfer.amount,
  shares: {transfer.to: transfer.amount},
);

Transfer _transfer(String from, String to, int amount) =>
    Transfer(from: from, to: to, amount: amount);

void main() {
  test('검산 예시 1: 송금을 기록하면 나머지만 남는다', () {
    final expenses = [
      _even(10000, 'a', 'abc'),
      _even(25000, 'b', 'abc'),
      _even(7000, 'c', 'ac'),
    ];
    expect(_balances(expenses), {'a': -5167, 'b': 13333, 'c': -8166});
    final suggested = suggestTransfers(_balances(expenses));
    expect(suggested, [_transfer('c', 'b', 8166), _transfer('a', 'b', 5167)]);

    expenses.add(_paid(suggested.first));
    expect(suggestTransfers(_balances(expenses)), [_transfer('a', 'b', 5167)]);
    // 일부만 보내면 나머지를 다시 제안한다.
    expenses.add(_paid(_transfer('a', 'b', 5000)));
    expect(suggestTransfers(_balances(expenses)), [_transfer('a', 'b', 167)]);
  });

  test('검산 예시 2: 같은 금액이면 id 가 작은 쪽을 먼저 고른다', () {
    final balances = {'d': -4000, 'b': 3000, 'c': -4000, 'a': 5000};
    expect(suggestTransfers(balances), [
      _transfer('c', 'a', 4000),
      _transfer('d', 'b', 3000),
      _transfer('d', 'a', 1000),
    ]);
  });

  test('정산할 것이 없으면 비어 있고, 합이 0 이 아니면 거부한다', () {
    expect(suggestTransfers({}), isEmpty);
    expect(suggestTransfers({'a': 0}), isEmpty);
    expect(() => suggestTransfers({'a': 1}), throwsArgumentError);
  });

  test('임의의 지출 1,000묶음: 제안대로 보내면 모두 0 이고 순서와 무관하다', () {
    final random = Random(20261230);
    for (var round = 0; round < 1000; round++) {
      final people = [
        for (var i = 0; i < 1 + random.nextInt(20); i++) 'p${100 + i}',
      ];
      final expenses = <_Expense>[
        for (var i = 0; i < 1 + random.nextInt(30); i++)
          () {
            final amount = 1 + random.nextInt(999999999);
            final paidBy = people[random.nextInt(people.length)];
            final sharing = {
              people[random.nextInt(people.length)],
              ...people.where((_) => random.nextBool()),
            };
            return (
              paidBy: paidBy,
              amount: amount,
              shares: splitEvenly(amount, people: sharing, paidBy: paidBy),
            );
          }(),
      ];
      final balances = _balances(expenses);
      expect(balances.values.fold(0, (sum, value) => sum + value), 0);
      final transfers = suggestTransfers(balances);
      final unsettled = balances.values.where((value) => value != 0).length;
      expect(transfers.length, lessThanOrEqualTo(max(0, unsettled - 1)));
      expect(transfers.every((t) => t.amount > 0 && t.from != t.to), isTrue);
      final settled = _balances([...expenses, ...transfers.map(_paid)]);
      expect(settled.values.every((value) => value == 0), isTrue);

      final shuffled = _balances(expenses.toList()..shuffle(random));
      expect(suggestTransfers(shuffled), transfers);
    }
  });
}
