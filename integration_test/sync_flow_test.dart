import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/backend/backend_client.dart';
import 'package:nest/core/backend/backend_config.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';

import '../test_backend/support/backend.dart';
import '../test_backend/support/device.dart';
import '../test_backend/support/network_switch.dart';
import 'support/account_app.dart';
import 'support/pump_until.dart';

/// 화면은 엄마(A), 같은 프로세스의 두 번째 DB 는 아빠(B)다.
/// 로컬 Supabase 와 PowerSync 가 켜져 있어야 한다.
/// `flutter test integration_test/sync_flow_test.dart -d <기기>
/// --dart-define-from-file=dart_defines.local.json`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('가져온 목록을 둘이 함께 쓰고, 끊겼다 이어져도 합쳐진다', (tester) async {
    final directory = Directory.systemTemp.createTempSync('nest_sync_e2e');
    addTearDown(() => directory.deleteSync(recursive: true));
    final api = await NetworkSwitch.to(
      Uri.parse(const String.fromEnvironment('SUPABASE_URL')),
    );
    final sync = await NetworkSwitch.to(
      Uri.parse(const String.fromEnvironment('POWERSYNC_URL')),
    );
    Finder tile(String name) => find.widgetWithText(ShoppingItemTile, name);
    Future<void> add(String name) async {
      await tester.enterText(byName('shopping.input.name'), name);
      await tester.tap(byName('shopping.input.add'));
      await tester.pumpUntilFound(tile(name));
    }

    final app = await tester.openApp(
      directory,
      overrides: [
        backendConfigProvider.overrideWithValue(
          BackendConfig.parse(
            url: '${api.url}',
            syncUrl: '${sync.url}',
            publishableKey: const String.fromEnvironment(
              'SUPABASE_PUBLISHABLE_KEY',
            ),
          ),
        ),
      ],
    );
    await add('우유');
    await add('계란');

    // 그룹을 만들고 B 가 참여한다.
    await tester.tap(byName('shopping.openGroups'));
    await tester.signInThroughUi();
    await tester.tapWhenFound('groups.create');
    await tester.pumpUntilFound(byName('groupName.field'));
    await tester.enterText(byName('groupName.field'), '우리집');
    await tester.tap(byName('groupName.submit'));
    await tester.tapWhenFound('group.invite.show');
    await tester.pumpUntilFound(byName('group.invite.code'));
    final code = tester.widget<Text>(byName('group.invite.code')).data!;
    final b = await Device.open();
    await b.signIn('아빠');
    // 화면은 읽기 쉽게 나눠 보여 준다.
    expect(await join(b.user, code.replaceAll('-', '')), 'joined');
    await b.waitUntil(() async => await b.count('groups') == 1);
    final groupId = (await b.rows('groups')).single['id']! as String;
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();

    // 이 휴대폰 목록을 가져온다.
    await tester.tapWhenFound('group.openShopping');
    await tester.pumpUntilFound(byName('shopping.import'));
    expect(tile('우유'), findsNothing);
    await tester.tapWhenFound('shopping.import.confirm');
    await tester.pumpUntilFound(tile('우유'));
    expect(tile('계란'), findsOneWidget);
    expect(byName('shopping.import'), findsNothing);
    await b.waitUntil(() async => (await b.items(groupId)).length == 2);

    // B 가 체크하면 A 의 화면에 보인다.
    final milk = (await b.items(groupId)).firstWhere((i) => i.name == '우유');
    await b.list(groupId).setChecked(milk.id, checked: true);
    final watch = Stopwatch()..start();
    await tester.pumpUntilFound(
      find.descendant(
        of: tile('우유'),
        matching: find.byWidgetPredicate((w) => w is Checkbox && w.value!),
      ),
    );
    debugPrint('B 의 체크가 보이기까지 ${watch.elapsedMilliseconds}ms');

    // A 가 담당자를 정하면 B 에게 보인다.
    await tester.tap(find.text('계란'));
    await tester.pumpAndSettle();
    await tester.tapWhenFound('shopping.assignee.${b.user.id}');
    await tester.tapWhenFound('shopping.edit.save');
    await tester.pumpUntilFound(find.text('아빠가 살게요'));
    await b.waitUntil(
      () async =>
          (await b.items(groupId))
              .any((item) => item.name == '계란' && item.assigneeId == b.user.id),
    );

    // 끊긴 채 적은 것은 이어진 뒤 B 에게 한 번만 간다.
    api.isOn = false;
    sync.isOn = false;
    await add('쌀');
    await tester.pumpUntilFound(find.textContaining('오프라인 · 보낼 변경'));
    expect(await b.names(groupId), hasLength(2));
    api.isOn = true;
    sync.isOn = true;
    await b.waitUntil(() async => (await b.items(groupId)).length == 3);
    expect(await b.names(groupId), ['쌀', '계란', '✓ 우유']);
    await tester.pumpAndSettle();

    await tester.closeApp(app);
    await api.close();
    await sync.close();
  });
}
