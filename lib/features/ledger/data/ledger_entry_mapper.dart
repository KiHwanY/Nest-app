import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/features/ledger/domain/ledger_category.dart';
import 'package:nest/features/ledger/domain/ledger_date.dart';
import 'package:nest/features/ledger/domain/ledger_entry.dart';

/// 엔진은 NOT NULL 을 강제하지 않는다. 필수값이 빠진 행 하나가 가계부 전체를
/// 오류로 만들지 않도록 조회에서 제외한다.
Expression<bool> hasRequiredValues($LedgerEntriesTable t) => Expression.and([
  for (final column in t.$columns)
    if (!column.$nullable) column.isNotNull(),
]);

/// 이 버전의 앱이 모르는 형식이면 null.
LedgerEntry? toLedgerEntry(LedgerEntryRow row) {
  final kind = LedgerKind.values.asNameMap()[row.kind];
  final spentOn = LedgerDate.tryParse(row.spentOn);
  final shares = _parseShares(row.shares);
  if (kind == null || spentOn == null || shares == null) return null;
  return LedgerEntry(
    id: row.id,
    kind: kind,
    amount: row.amount,
    title: row.title,
    category: LedgerCategory.parse(row.category),
    spentOn: spentOn,
    paidBy: row.paidBy,
    shares: shares,
    revision: row.revision,
    createdBy: row.createdBy,
  );
}

Map<String, int>? _parseShares(String text) {
  try {
    final json = jsonDecode(text);
    if (json is! Map<String, Object?>) return null;
    return {
      for (final MapEntry(:key, :value) in json.entries) key: value! as int,
    };
  } on Object {
    return null;
  }
}
