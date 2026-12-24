import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/backend/backend_client.dart';
import 'package:nest/core/backend/backend_config.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';

import '../test_backend/support/backend.dart';
import '../test_backend/support/network_switch.dart';
import 'support/account_app.dart';
import 'support/pump_until.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('오프라인에서 적은 채 내보내지면 거부된 항목을 화면에서 볼 수 있다', (tester) async {
    final directory = Directory.systemTemp.createTempSync('nest_qa3b');
    addTearDown(() => directory.deleteSync(recursive: true));
    final api = await NetworkSwitch.to(
      Uri.parse(const String.fromEnvironment('SUPABASE_URL')),
    );
    final sync = await NetworkSwitch.to(
      Uri.parse(const String.fromEnvironment('POWERSYNC_URL')),
    );
    final owner = await signIn(name: '주인');
    final groupId = await createGroup(owner);
    final code = await inviteCode(owner, groupId);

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
    Finder tile(String name) => find.widgetWithText(ShoppingItemTile, name);
    Future<void> add(String name) async {
      await tester.enterText(byName('shopping.input.name'), name);
      await tester.tap(byName('shopping.input.add'));
      await tester.pumpUntilFound(tile(name));
    }

    await add('쌀');
    await tester.tap(byName('shopping.openGroups'));
    await tester.signInThroughUi(name: '아빠');
    await tester.tapWhenFound('groups.join');
    await tester.pumpUntilFound(byName('join.code'));
    await tester.enterText(byName('join.code'), code);
    await tester.tap(byName('join.submit'));
    await tester.tapWhenFound('group.openShopping');
    await tester.pumpUntilFound(byName('shopping.listSwitcher'));
    await add('계란');

    api.isOn = false;
    sync.isOn = false;
    await add('오프라인 우유');
    await tester.pumpUntilFound(find.textContaining('오프라인 · 보낼 변경'));
    await tester.enterText(byName('shopping.input.name'), '입력 중');

    final reply = await owner.rpc('remove_member', {
      'group_id': groupId,
      'user_id': await _memberId(owner, groupId),
    });
    expect(reply.isOk, isTrue, reason: '$reply');
    api.isOn = true;
    sync.isOn = true;

    await tester.pumpUntilFound(byName('shopping.lost.dismiss'));
    debugPrint('QA 내보냄 안내 표시, 쌀 ${tile('쌀').evaluate().length}개');
    expect(find.text('입력 중'), findsOneWidget);
    expect(tile('쌀'), findsOneWidget);
    final database = await app.read(appDatabaseProvider.future);
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final rejections = await database.sync.watchRejections().first;
    debugPrint(
      'QA 거부 기록 ${rejections.length}건, '
      '상태 줄 ${byName('shopping.sync').evaluate().length}개, '
      '목록 고르기 ${byName('shopping.listSwitcher').evaluate().length}개',
    );
    await tester.tap(byName('shopping.lost.dismiss'));
    await tester.pumpAndSettle();
    expect(rejections, hasLength(1));
    expect(
      find.text('보내지 못한 변경 1개'),
      findsOneWidget,
      reason: '내보내진 사람이 적은 것이 말없이 사라지면 안 된다(결정 4)',
    );
    await tester.closeApp(app);
    await api.close();
    await sync.close();
  });
}

/// [groupId] 에서 소유자가 아닌 구성원의 계정 id.
Future<String> _memberId(TestUser owner, String groupId) async {
  final reply = await owner.select(
    'group_members?select=user_id&group_id=eq.$groupId'
    '&user_id=neq.${owner.id}&deleted_at=is.null',
  );
  return (reply.rows.single! as Map<String, Object?>)['user_id']! as String;
}
