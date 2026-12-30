/// 똑같이 나눈 몫. 합은 항상 [amount] 다.
///
/// 나누어떨어지지 않고 남는 원은 낸 사람부터, 그다음 사용자 id 순으로 1원씩
/// 더한다. [people] 이 비어 있으면 [ArgumentError].
Map<String, int> splitEvenly(
  int amount, {
  required Set<String> people,
  required String paidBy,
}) {
  if (people.isEmpty) throw ArgumentError.value(people, 'people', '비어 있음');
  if (amount < 0) throw ArgumentError.value(amount, 'amount', '음수');
  final order = [
    if (people.contains(paidBy)) paidBy,
    ...people.where((person) => person != paidBy).toList()..sort(),
  ];
  final base = amount ~/ order.length;
  final rest = amount % order.length;
  return {
    for (final (index, person) in order.indexed)
      person: index < rest ? base + 1 : base,
  };
}
