import 'package:characters/characters.dart';
import 'package:nest/core/text/visible_text.dart';
import 'package:nest/features/ledger/domain/ledger_category.dart';
import 'package:nest/features/ledger/domain/ledger_date.dart';
import 'package:nest/features/ledger/domain/money.dart';

enum ExpenseInputError {
  emptyAmount,
  amountTooLarge,
  titleTooLong,
  nobody,
  tooManyPeople,

  /// 몫의 합이 금액과 다르거나 음수인 몫이 있다.
  sharesMismatch,
}

/// 검증을 통과한 지출. 보이는 글자가 없는 내용은 null 이 된다.
final class ExpenseInput {
  factory({
    required int amount,
    required LedgerDate spentOn,
    required String paidBy,
    required Map<String, int> shares,
    String? title,
    LedgerCategory category = LedgerCategory.other,
  }) {
    final error = validate(amount: amount, shares: shares, title: title);
    if (error != null) throw ArgumentError(error.name);
    return ExpenseInput._(
      amount: amount,
      title: _clean(title),
      category: category,
      spentOn: spentOn,
      paidBy: paidBy,
      shares: Map.unmodifiable(shares),
    );
  }

  const new _({
    required this.amount,
    required this.title,
    required this.category,
    required this.spentOn,
    required this.paidBy,
    required this.shares,
  });

  static const int maxTitleLength = 100;

  /// 고칠 때는 이미 나간 사람이 함께 있을 수 있어 그룹 정원(20명)보다 많다.
  static const int maxPeople = 40;

  /// 서버가 받는 한도. 보이는 글자 하나가 코드포인트 수십 개일 수 있다.
  static const int _maxTitleRunes = 1000;

  final int amount;
  final String? title;
  final LedgerCategory category;
  final LedgerDate spentOn;
  final String paidBy;
  final Map<String, int> shares;

  static ExpenseInputError? validate({
    required int? amount,
    required Map<String, int> shares,
    String? title,
  }) {
    if (amount == null || amount < 1) return ExpenseInputError.emptyAmount;
    if (amount > maxWon) return ExpenseInputError.amountTooLarge;
    if ((title ?? '').runes.length > _maxTitleRunes ||
        (_clean(title) ?? '').characters.length > maxTitleLength) {
      return ExpenseInputError.titleTooLong;
    }
    if (shares.isEmpty) return ExpenseInputError.nobody;
    if (shares.length > maxPeople) return ExpenseInputError.tooManyPeople;
    if (shares.values.any((won) => won < 0) ||
        shares.values.fold(0, (sum, won) => sum + won) != amount) {
      return ExpenseInputError.sharesMismatch;
    }
    return null;
  }

  static String? _clean(String? title) =>
      cleanVisibleText(title ?? '', maxCodePoints: _maxTitleRunes);
}
