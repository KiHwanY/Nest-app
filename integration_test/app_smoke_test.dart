import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/main.dart' as app;

import 'support/pump_until.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('실제 기기에서 앱이 실행되고 장보기 화면이 열린다', (tester) async {
    app.main();
    await tester.pumpUntilFound(find.byKey(const Key('shopping.input.name')));

    expect(find.byKey(const Key('shopping.screen')), findsOneWidget);
  });
}
