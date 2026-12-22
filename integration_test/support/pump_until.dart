import 'package:flutter_test/flutter_test.dart';

extension PumpUntil on WidgetTester {
  /// 실제 DB 는 끝나는 시점을 알 수 없으므로 나타날 때까지 최대 10초 기다린다.
  Future<void> pumpUntilFound(Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsOneWidget);
    await pumpAndSettle();
  }
}
