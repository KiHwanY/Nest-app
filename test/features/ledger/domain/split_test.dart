import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/ledger/domain/split.dart';

void main() {
  test('남는 원은 낸 사람부터, 그다음 id 순으로 더한다', () {
    final cases = [
      (10000, 'a', 'abc', {'a': 3334, 'b': 3333, 'c': 3333}),
      (20000, 'b', 'abc', {'a': 6667, 'b': 6667, 'c': 6666}),
      (10000, 'a', 'bcd', {'b': 3334, 'c': 3333, 'd': 3333}),
      (2, 'a', 'abc', {'a': 1, 'b': 1, 'c': 0}),
      (25000, 'b', 'abc', {'a': 8333, 'b': 8334, 'c': 8333}),
    ];
    for (final (amount, paidBy, people, expected) in cases) {
      for (final order in [people.split(''), people.split('').reversed]) {
        expect(
          splitEvenly(amount, people: order.toSet(), paidBy: paidBy),
          expected,
        );
      }
    }
  });

  test('1~1,000원과 1~20명의 모든 조합에서 합이 같고 차이는 1원 이하다', () {
    for (var count = 1; count <= 20; count++) {
      final people = {for (var i = 0; i < count; i++) 'p${100 + i}'};
      for (var amount = 1; amount <= 1000; amount++) {
        final shares = splitEvenly(
          amount,
          people: people,
          paidBy: 'p${100 + amount % 21}',
        );
        final values = shares.values.toList()..sort();
        if (shares.length != count ||
            values.fold(0, (sum, value) => sum + value) != amount ||
            values.last - values.first > 1 ||
            values.first < 0) {
          fail('$amount원, $count명: $shares');
        }
      }
    }
  });

  test('나눌 사람이 없거나 음수면 거부한다', () {
    expect(() => splitEvenly(1, people: {}, paidBy: 'a'), throwsArgumentError);
    expect(
      () => splitEvenly(-1, people: {'a'}, paidBy: 'a'),
      throwsArgumentError,
    );
  });
}
