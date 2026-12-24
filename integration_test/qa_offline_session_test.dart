import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nest/core/backend/backend_client.dart';
import 'package:nest/core/backend/backend_config.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/account_app.dart';
import 'support/pump_until.dart';

const _storage = FlutterSecureStorage(
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  ),
);

/// 2단계 AC20. 서버를 끄지 않고 닿지 않는 주소로 오프라인을
/// 흉내 내며, 저장된 access token 을 만료된 것으로 바꿔 만료를 흉내 낸다.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('만료 세션으로 오프라인 시작, 재연결, 오프라인 로그아웃', (tester) async {
    final directory = Directory.systemTemp.createTempSync('nest_qa_offline');
    addTearDown(() => directory.deleteSync(recursive: true));
    final offline = [
      backendConfigProvider.overrideWithValue(
        BackendConfig.parse(
          url: 'http://127.0.0.1:1',
          syncUrl: 'http://127.0.0.1:1',
          publishableKey: const String.fromEnvironment(
            'SUPABASE_PUBLISHABLE_KEY',
          ),
        ),
      ),
    ];
    Finder tile(String name) => find.widgetWithText(ShoppingItemTile, name);

    Future<void> add(String name) async {
      await tester.enterText(byName('shopping.input.name'), name);
      await tester.tap(byName('shopping.input.add'));
      await tester.pumpUntilFound(tile(name));
    }

    final first = await tester.openApp(directory);
    await add('쌀');
    await tester.tap(byName('shopping.openGroups'));
    final email = await tester.signInThroughUi();
    await tester.tapWhenFound('groups.create');
    await tester.pumpUntilFound(byName('groupName.field'));
    await tester.enterText(byName('groupName.field'), '우리집');
    await tester.tap(byName('groupName.submit'));
    await tester.pumpUntilFound(byName('group.screen'));
    await tester.closeApp(first);

    // 저장된 세션의 access token 만 만료된 것으로 바꾼다.
    final support = await getApplicationSupportDirectory();
    final installId = File('${support.path}/install_id').readAsStringSync();
    final key = 'session.$installId';
    final session =
        jsonDecode((await _storage.read(key: key))!) as Map<String, Object?>;
    String part(Map<String, Object?> value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    const past = 1000000000;
    final userId = (session['user']! as Map<String, Object?>)['id'];
    session['access_token'] = [
      part({'alg': 'HS256', 'typ': 'JWT'}),
      part({'sub': userId, 'exp': past, 'role': 'authenticated'}),
      'c2ln',
    ].join('.');
    session['expires_at'] = past;
    await _storage.write(key: key, value: jsonEncode(session));

    final second = await tester.openApp(directory, overrides: offline);
    await tester.pumpUntilFound(find.text('우리집'));
    expect(tile('쌀'), findsNothing);
    await add('우유');
    await tester.pumpUntilFound(find.text('오프라인 · 보낼 변경 1개'));
    await tester.tap(byName('shopping.openGroups'));
    await tester.pumpUntilFound(find.text('우리집'));
    await tester.tapWhenFound('groups.openAccount');
    await tester.pumpUntilFound(byName('account.name'));
    // 갱신 실패가 지나간 뒤에도 로그인 상태여야 한다.
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('엄마'), findsOneWidget);
    expect(find.text(email), findsOneWidget);
    expect(byName('auth.email'), findsNothing);
    expect(Supabase.instance.client.auth.currentSession!.isExpired, isTrue);
    await tester.closeApp(second);

    final third = await tester.openApp(directory);
    await tester.tap(byName('shopping.openGroups'));
    await tester.pumpUntilFound(find.text('우리집'));
    for (
      var i = 0;
      i < 300 && Supabase.instance.client.auth.currentSession!.isExpired;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(Supabase.instance.client.auth.currentSession!.isExpired, isFalse);
    final rows = await Supabase.instance.client.from('profiles').select();
    expect(rows.single['display_name'], '엄마');
    expect(find.text('우리집'), findsOneWidget);
    final database = await third.read(appDatabaseProvider.future);
    expect(await database.sync.flush(const Duration(seconds: 15)), isTrue);
    await tester.closeApp(third);

    // 오프라인 로그아웃은 보내지 못한 변경을 버릴지 묻고 로컬에서 끝난다. 다시
    // 연결해도 로그아웃 상태다.
    final fourth = await tester.openApp(directory, overrides: offline);
    await tester.pumpUntilFound(tile('우유'));
    await add('콩');
    await tester.openAccount();
    await tester.tap(byName('account.signOut'));
    await tester.pumpUntilFound(find.text('보내지 못한 변경 1개가 사라져요'));
    await tester.tap(byName('account.signOut.discard'));
    await tester.pumpUntilFound(byName('auth.email'));
    await tester.closeApp(fourth);

    final fifth = await tester.openApp(directory);
    await tester.pumpUntilFound(tile('쌀'));
    expect(find.byType(ShoppingItemTile), findsOneWidget);
    await tester.tap(byName('shopping.openGroups'));
    await tester.pumpUntilFound(byName('auth.email'));
    await tester.closeApp(fifth);
  });
}
