import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';

void main() {
  testWidgets('앱을 열면 홈 화면이 표시된다', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: NestApp()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home.title')), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Nest'), findsOneWidget);
    expect(find.text('Nest'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
