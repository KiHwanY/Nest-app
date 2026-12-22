import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('실제 기기에서 앱이 실행되고 홈 화면이 표시된다', (tester) async {
    app.main();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home.title')), findsOneWidget);
  });
}
