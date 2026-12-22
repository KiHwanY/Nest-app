import 'package:nest/core/time/clock.dart';

final class FakeClock implements Clock {
  new([DateTime? start]) : now = start ?? DateTime.utc(2026, 12, 22, 9);

  DateTime now;

  void advance([Duration duration = const Duration(minutes: 1)]) =>
      now = now.add(duration);

  @override
  DateTime nowUtc() => now;
}
