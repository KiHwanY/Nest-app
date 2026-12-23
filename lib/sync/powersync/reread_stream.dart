import 'dart:async';

/// 구독하면 [read] 의 값을 주고, [signals] 가 올 때마다 다시 읽어 달라졌을 때만
/// 알린다. 읽는 중에 온 신호는 한 번으로 합친다.
///
/// [isClosed] 가 true 이면 원본이 닫히는 중이므로 읽기 오류를 알리지 않는다.
Stream<T> rereadOn<T extends Object>(
  List<Stream<void>> signals,
  Future<T> Function() read, {
  required bool Function(T, T) isSame,
  required bool Function() isClosed,
}) => Stream.multi((controller) {
  var isReading = false;
  var isStale = false;
  T? last;

  Future<void> refresh() async {
    isStale = true;
    if (isReading) return;
    isReading = true;
    while (isStale && !controller.isClosed) {
      isStale = false;
      try {
        final value = await read();
        if (controller.isClosed) break;
        if (last case final last? when isSame(last, value)) continue;
        last = value;
        controller.add(value);
      } on Object catch (error, stackTrace) {
        if (isClosed() || controller.isClosed) break;
        controller.addError(error, stackTrace);
      }
    }
    isReading = false;
  }

  final subscriptions = [
    for (final signal in signals)
      signal.listen((_) => refresh(), onError: controller.addError),
  ];
  controller.onCancel = () =>
      Future.wait([for (final s in subscriptions) s.cancel()]);
  unawaited(refresh());
});
