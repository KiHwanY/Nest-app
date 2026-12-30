import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:nest/core/time/clock.dart';

part 'ledger_date.freezed.dart';

/// 시간대 없는 날짜 `YYYY-MM-DD`. 여행 중에 봐도 적은 날 그대로다. 글자 순서가
/// 날짜 순서와 같다.
extension type const LedgerDate._(String value) {
  /// 이 휴대폰의 시간대로 본 오늘.
  factory today(Clock clock) => LedgerDate.of(clock.nowUtc().toLocal());

  /// [day] 의 시각과 시간대는 버린다. 서버가 받는 범위를 벗어나면 가까운 끝으로
  /// 맞춘다. 휴대폰 시계가 크게 틀려도 지출을 잃지 않는다.
  factory of(DateTime day) {
    if (day.year < firstYear) return const LedgerDate._('$firstYear-01-01');
    if (day.year > lastYear) return const LedgerDate._('$lastYear-12-31');
    return LedgerDate._('${day.year}-${_two(day.month)}-${_two(day.day)}');
  }

  static const int firstYear = 2000;
  static const int lastYear = 2100;

  static LedgerDate? tryParse(String text) {
    if (!_format.hasMatch(text)) return null;
    final parts = text.split('-').map(int.parse).toList();
    // 2월 30일은 3월로 넘어가 글자가 달라진다.
    final date = LedgerDate.of(DateTime.utc(parts[0], parts[1], parts[2]));
    return date.value == text ? date : null;
  }

  static final _format = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  LedgerMonth get month => LedgerMonth(
    int.parse(value.substring(0, 4)),
    int.parse(value.substring(5, 7)),
  );

  int get day => int.parse(value.substring(8));
}

@freezed
abstract class LedgerMonth with _$LedgerMonth {
  const factory(int year, int month) = _LedgerMonth;

  const new _();

  LedgerMonth get previous =>
      month == 1 ? LedgerMonth(year - 1, 12) : LedgerMonth(year, month - 1);

  LedgerMonth get next =>
      month == 12 ? LedgerMonth(year + 1, 1) : LedgerMonth(year, month + 1);

  /// 이 달의 날짜가 모두 이것으로 시작한다. `2026-12-`
  String get prefix => '$year-${_two(month)}-';
}

String _two(int value) => value.toString().padLeft(2, '0');
