import 'package:freezed_annotation/freezed_annotation.dart';

part 'settlement.freezed.dart';

/// [from] 이 [to] 에게 보내는 [amount] 원.
@freezed
abstract class Transfer with _$Transfer {
  const factory({
    required String from,
    required String to,
    required int amount,
  }) = _Transfer;
}

/// 모든 잔액을 0 으로 만드는 송금 목록. 받을 돈이 양수, 보낼 돈이 음수다.
///
/// 가장 많이 받을 사람과 가장 많이 보낼 사람을 되풀이해 잇는다. 같으면 사용자 id
/// 가 작은 쪽이므로 같은 데이터면 모든 기기의 결과가 같다. 합이 0 이 아니면
/// [ArgumentError].
List<Transfer> suggestTransfers(Map<String, int> balances) {
  if (balances.values.fold(0, (sum, value) => sum + value) != 0) {
    throw ArgumentError.value(balances.length, 'balances', '합이 0 이 아님');
  }
  final left = {
    for (final person in balances.keys.toList()..sort())
      if (balances[person] case final value? when value != 0) person: value,
  };
  final transfers = <Transfer>[];
  while (left.isNotEmpty) {
    // 값이 같으면 앞의 것을 유지하므로 id 순이 지켜진다.
    final to = left.keys.reduce((a, b) => left[b]! > left[a]! ? b : a);
    final from = left.keys.reduce((a, b) => left[b]! < left[a]! ? b : a);
    final credit = left[to]!;
    final debt = -left[from]!;
    final amount = credit < debt ? credit : debt;
    transfers.add(Transfer(from: from, to: to, amount: amount));
    for (final (person, change) in [(to, -amount), (from, amount)]) {
      final value = left[person]! + change;
      value == 0 ? left.remove(person) : left[person] = value;
    }
  }
  return transfers;
}
