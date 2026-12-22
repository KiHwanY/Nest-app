import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/time/clock.dart';

void main() {
  test('현재 시각을 UTC 밀리초 단위로 돌려준다', () {
    final before = DateTime.timestamp().millisecondsSinceEpoch;
    final now = const SystemClock().nowUtc();
    final after = DateTime.timestamp().millisecondsSinceEpoch;

    expect(now.isUtc, isTrue);
    expect(now.microsecond, 0);
    expect(now.millisecondsSinceEpoch, inInclusiveRange(before, after));
  });
}
