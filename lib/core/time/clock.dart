import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'clock.g.dart';

abstract interface class Clock {
  /// UTC 현재 시각. DB 에 저장했다가 읽은 값과 같도록 밀리초까지만 담는다.
  DateTime nowUtc();
}

final class SystemClock implements Clock {
  const new();

  @override
  DateTime nowUtc() => DateTime.fromMillisecondsSinceEpoch(
    DateTime.timestamp().millisecondsSinceEpoch,
    isUtc: true,
  );
}

@Riverpod(keepAlive: true)
Clock clock(Ref ref) => const SystemClock();
