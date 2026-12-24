import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/db/database_path.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';

import 'support/pump_until.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('장보기 목록이 서버 없이 동작하고 다시 열어도 남는다', (tester) async {
    final httpOverrides = _CountingHttpOverrides();
    HttpOverrides.global = httpOverrides;
    final directory = Directory.systemTemp.createTempSync('nest_e2e');
    addTearDown(() {
      HttpOverrides.global = null;
      directory.deleteSync(recursive: true);
    });

    Future<ProviderContainer> openApp() async {
      final container = ProviderContainer(
        overrides: [
          databasePathProvider.overrideWith(
            (ref) async => '${directory.path}/nest.db',
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          key: UniqueKey(),
          container: container,
          child: const NestApp(),
        ),
      );
      await tester.pumpUntilFound(find.byKey(const Key('shopping.input.name')));
      return container;
    }

    Future<void> closeApp(ProviderContainer container) async {
      final database = await container.read(appDatabaseProvider.future);
      await tester.pumpWidget(const SizedBox());
      // 구독을 먼저 정리해야 한다. 일시정지된 구독이 남아 있으면 close 가
      // 끝나지 않는다.
      container.dispose();
      await database.close().timeout(const Duration(seconds: 5));
    }

    Finder tile(String name) => find.widgetWithText(ShoppingItemTile, name);

    final first = await openApp();
    for (final name in ['우유', '계란', '두부']) {
      await tester.enterText(
        find.byKey(const Key('shopping.input.name')),
        name,
      );
      await tester.tap(find.byKey(const Key('shopping.input.add')));
      await tester.pumpUntilFound(tile(name));
    }
    await tester.tap(
      find.descendant(of: tile('계란'), matching: find.byType(Checkbox)),
    );
    await tester.pumpUntilFound(find.text('완료 1'));
    await tester.drag(tile('두부'), const Offset(-600, 0));
    await tester.pumpUntilFound(find.text('두부 삭제됨'));
    await closeApp(first);

    final second = await openApp();
    await tester.pumpUntilFound(tile('우유'));
    expect(find.byType(ShoppingItemTile), findsNWidgets(2));
    expect(find.text('완료 1'), findsOneWidget);
    expect(tile('두부'), findsNothing);
    expect(httpOverrides.connectionCount, 0);
    await closeApp(second);
  });
}

final class _CountingHttpOverrides extends HttpOverrides {
  int connectionCount = 0;

  /// 앱은 켜질 때 서버용 client 를 만들지만, 로그인하지 않았으면 쓰지 않는다.
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)
        ..connectionFactory = (uri, proxyHost, proxyPort) {
          connectionCount++;
          return Socket.startConnect(uri.host, uri.port);
        };
}
