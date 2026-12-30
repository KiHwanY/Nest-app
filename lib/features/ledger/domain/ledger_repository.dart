import 'package:nest/features/ledger/domain/ledger_date.dart';
import 'package:nest/features/ledger/domain/ledger_entry.dart';
import 'package:nest/features/ledger/domain/ledger_input.dart';
import 'package:nest/features/ledger/domain/settlement.dart';

/// 그룹 하나의 가계부. 쓰기는 이 기기에 먼저 저장되고 나중에 올라간다.
///
/// 그룹이 더는 내 것이 아니면 모든 쓰기가 [LedgerGoneException] 을 던지고
/// 아무것도 저장하지 않는다.
abstract interface class LedgerRepository {
  /// 그 달의 지출과 송금. 최근 날짜가 먼저다.
  Stream<List<LedgerEntry>> watchMonth(LedgerMonth month);

  /// 사람마다 받을 돈(양수)이나 보낼 돈(음수). 0 인 사람은 빠진다.
  Stream<Map<String, int>> watchBalances();

  /// 모든 송금 기록. 최근 날짜가 먼저다.
  Stream<List<LedgerEntry>> watchTransfers();

  /// 없거나 삭제됐으면 null.
  Future<LedgerEntry?> find(String id);

  /// 새 지출의 id 를 돌려준다.
  Future<String> addExpense(ExpenseInput input);

  /// [base] 는 사용자가 고치기 시작할 때 본 값이다. 거기서 달라진 것만 쓴다.
  ///
  /// 그사이 금액·낸 사람·몫이 바뀌었는데 그것을 고치려 하면
  /// [LedgerEntryChangedException], 없거나 삭제된 지출이면
  /// [LedgerEntryNotFoundException].
  Future<void> editExpense(
    String id,
    ExpenseInput input, {
    required LedgerEntry base,
  });

  /// 같은 사람·금액·날짜의 송금 기록이 이미 있는지.
  Future<bool> hasSameTransfer(Transfer transfer, LedgerDate date);

  /// 새 기록의 id 를 돌려준다. 고칠 수 없고 지우고 다시 적는다.
  Future<String> recordTransfer(Transfer transfer, LedgerDate date);

  Future<void> softDelete(String id);

  Future<void> restore(String id);
}

/// 그룹에서 나갔거나, 내보내졌거나, 그룹이 삭제됐다.
final class LedgerGoneException implements Exception {
  const new();
}

final class LedgerEntryNotFoundException implements Exception {
  const new();
}

/// 고치는 사이 다른 사람이 금액을 바꿨다. [current] 를 새 기준으로 다시 저장할
/// 수 있다.
final class LedgerEntryChangedException implements Exception {
  const new(this.current);

  final LedgerEntry current;
}
