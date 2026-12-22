import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/db/database_path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../test_backend/support/backend.dart';
import 'support/pump_until.dart';

/// 로컬 Supabase 가 켜져 있어야 한다.
/// `flutter test integration_test/auth_flow_test.dart -d <기기>
/// --dart-define-from-file=dart_defines.local.json`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Finder key(String value) => find.byKey(Key(value));

  testWidgets('로그인이 재시작 뒤에도 남고, 계정을 지울 수 있다', (tester) async {
    final directory = Directory.systemTemp.createTempSync('nest_auth_e2e');
    addTearDown(() => directory.deleteSync(recursive: true));

    Future<ProviderContainer> openGroups() async {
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
      await tester.pumpUntilFound(key('shopping.input.name'));
      await tester.tap(key('shopping.openGroups'));
      return container;
    }

    Future<void> closeApp(ProviderContainer container) async {
      final database = await container.read(appDatabaseProvider.future);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await database.close().timeout(const Duration(seconds: 5));
      await Supabase.instance.dispose();
    }

    Future<void> submit(String field, String text) async {
      await tester.enterText(key(field), text);
      await tester.tap(key('auth.submit'));
    }

    final email = newEmail();
    final first = await openGroups();
    await tester.pumpUntilFound(key('auth.email'));
    await submit('auth.email', email);
    await tester.pumpUntilFound(key('auth.code'));
    await submit('auth.code', (await readMail(email)).code);
    await tester.pumpUntilFound(key('auth.displayName'));
    await submit('auth.displayName', '엄마');
    await tester.pumpUntilFound(key('groups.screen'));

    final session = Supabase.instance.client.auth.currentSession!;
    expect(await _filesContaining(session.refreshToken!), isEmpty);
    await closeApp(first);

    final second = await openGroups();
    await tester.pumpUntilFound(key('groups.openAccount'));
    await tester.tap(key('groups.openAccount'));
    await tester.pumpUntilFound(key('account.name'));
    expect(find.text('엄마'), findsOneWidget);
    expect(find.text(email), findsOneWidget);

    await tester.tap(key('account.delete'));
    await tester.pumpUntilFound(key('account.delete.confirm'));
    await tester.enterText(key('account.delete.confirm'), '삭제');
    await tester.pumpAndSettle();
    await tester.tap(key('account.delete.submit'));
    await tester.pumpUntilFound(key('auth.email'));
    await closeApp(second);

    final third = await openGroups();
    await tester.pumpUntilFound(key('auth.email'));
    await closeApp(third);
  });
}

/// 앱이 쓸 수 있는 폴더에서 [secret] 이 든 파일을 찾는다.
Future<List<String>> _filesContaining(String secret) async {
  final support = await getApplicationSupportDirectory();
  final root = support.parent.parent;
  final files = root
      .listSync(recursive: true, followLinks: false)
      .whereType<File>()
      .toList();
  // 검사가 엉뚱한 폴더를 보고 통과하지 않게 한다.
  expect(files.map((f) => f.path), contains(endsWith('/install_id')));
  return [
    for (final file in files)
      if (latin1.decode(file.readAsBytesSync()).contains(secret)) file.path,
  ];
}
