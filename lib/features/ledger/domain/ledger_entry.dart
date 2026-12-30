import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:nest/features/ledger/domain/ledger_category.dart';
import 'package:nest/features/ledger/domain/ledger_date.dart';

part 'ledger_entry.freezed.dart';

/// 송금은 "보낸 사람이 냈고, 받은 사람의 몫이 전액" 인 기록이다.
enum LedgerKind { expense, transfer }

@freezed
abstract class LedgerEntry with _$LedgerEntry {
  const factory({
    required String id,
    required LedgerKind kind,

    /// 원 단위.
    required int amount,

    /// 송금이면 뜻이 없다.
    required LedgerCategory category,
    required LedgerDate spentOn,
    required String paidBy,

    /// 사용자 id 와 몫. 합은 [amount] 와 같다.
    required Map<String, int> shares,

    /// 금액·낸 사람·몫을 쓸 때마다 바뀐다.
    required String revision,
    required String createdBy,
    String? title,
  }) = _LedgerEntry;
}
