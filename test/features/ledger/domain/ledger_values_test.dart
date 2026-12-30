import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/ledger/domain/ledger_category.dart';
import 'package:nest/features/ledger/domain/ledger_date.dart';
import 'package:nest/features/ledger/domain/ledger_input.dart';
import 'package:nest/features/ledger/domain/money.dart';

import '../../../support/fake_clock.dart';

void main() {
  test('날짜는 있는 날만 받고 휴대폰의 시간대를 따른다', () {
    for (final text in [
      '2026-12-24',
      '2028-02-29',
      '2000-01-01',
      '2100-12-31',
    ]) {
      expect(LedgerDate.tryParse(text)?.value, text);
    }
    for (final text in [
      '2026-02-29',
      '2026-13-01',
      '2026-1-1',
      '1999-12-31',
      '2101-01-01',
      '2026-12-24T00:00:00Z',
      'today',
      '',
    ]) {
      expect(LedgerDate.tryParse(text), isNull, reason: text);
    }
    // 자정 앞뒤에도 이 휴대폰의 그날이다.
    for (final local in [
      DateTime(2026, 12, 24, 23, 30),
      DateTime(2026, 12, 24, 0, 30),
    ]) {
      expect(LedgerDate.today(FakeClock(local.toUtc())).value, '2026-12-24');
    }
    // 시계가 크게 틀려도 서버가 받는 날짜다.
    expect(LedgerDate.of(DateTime(1970)).value, '2000-01-01');
    expect(LedgerDate.of(DateTime(9999)).value, '2100-12-31');
  });

  test('달은 해를 넘어 이동한다', () {
    const december = LedgerMonth(2026, 12);
    expect(december.next, const LedgerMonth(2027, 1));
    expect(december.next.previous, december);
    expect(LedgerDate.tryParse('2026-12-24')!.month, december);
    expect(const LedgerMonth(2027, 1).prefix, '2027-01-');
  });

  test('모르는 카테고리는 기타다', () {
    expect(LedgerCategory.parse('dining'), LedgerCategory.dining);
    expect(LedgerCategory.parse('pets'), LedgerCategory.other);
    expect(LedgerCategory.parse(null), LedgerCategory.other);
    for (final category in LedgerCategory.values) {
      expect(category.name, matches(r'^[a-z_]{1,30}$'));
    }
  });

  test('금액을 쉼표로 보이고 사람이 적은 대로 읽는다', () {
    expect([0, 999, 1000, 13333, 999999999, -5167].map(formatWon), [
      '0원',
      '999원',
      '1,000원',
      '13,333원',
      '999,999,999원',
      '-5,167원',
    ]);
    expect(['10000', '10,000', ' 10 000원 '].map(parseWon), [
      10000,
      10000,
      10000,
    ]);
    for (final text in ['', '원', '1.5', '-1', '만원']) {
      expect(parseWon(text), isNull, reason: text);
    }
    expect(parseWon('9' * 30), greaterThan(maxWon));
  });

  test('지출을 검사한다', () {
    ExpenseInputError? check(
      int? amount,
      Map<String, int> shares, [
      String? title,
    ]) => ExpenseInput.validate(amount: amount, shares: shares, title: title);
    expect(check(10, {'a': 4, 'b': 6}, '치킨'), isNull);
    expect(check(999999999, {'a': 999999999, 'b': 0}), isNull);
    expect(check(null, {'a': 1}), ExpenseInputError.emptyAmount);
    expect(check(0, {'a': 0}), ExpenseInputError.emptyAmount);
    expect(
      check(1000000000, {'a': 1000000000}),
      ExpenseInputError.amountTooLarge,
    );
    expect(check(10, {}), ExpenseInputError.nobody);
    expect(
      check(41, {for (var i = 0; i < 41; i++) '$i': 1}),
      ExpenseInputError.tooManyPeople,
    );
    expect(check(10, {'a': 9}), ExpenseInputError.sharesMismatch);
    expect(check(10, {'a': 11}), ExpenseInputError.sharesMismatch);
    expect(check(10, {'a': 11, 'b': -1}), ExpenseInputError.sharesMismatch);
    expect(check(10, {'a': 10}, '가' * 100), isNull);
    expect(check(10, {'a': 10}, '가' * 101), ExpenseInputError.titleTooLong);
    expect(check(10, {'a': 10}, '👨‍👩‍👧‍👦' * 100), isNull);
    expect(
      check(10, {'a': 10}, 'a${'\u0301' * 1000}'),
      ExpenseInputError.titleTooLong,
    );
  });

  test('내용의 숨은 글자를 지우고, 남는 것이 없으면 null 이다', () {
    ExpenseInput input(String? title) => ExpenseInput(
      amount: 10,
      title: title,
      spentOn: LedgerDate.tryParse('2026-12-24')!,
      paidBy: 'a',
      shares: {'a': 10},
    );
    expect(input('  치\u200B킨\n두 마리 ').title, '치킨 두 마리');
    expect(input('\u200B \u3164').title, isNull);
    expect(input(null).title, isNull);
    expect(() => input('가' * 101), throwsArgumentError);
    expect(() => input(null).shares['b'] = 1, throwsUnsupportedError);
  });
}
