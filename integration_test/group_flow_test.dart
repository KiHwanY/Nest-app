import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/features/groups/presentation/widgets/member_tile.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';

import 'support/account_app.dart';
import 'support/pump_until.dart';

/// 로컬 Supabase 가 켜져 있어야 한다.
/// `flutter test integration_test/group_flow_test.dart -d <기기>
/// --dart-define-from-file=dart_defines.local.json`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('그룹을 만들고, 다른 계정이 초대 코드로 참여한다', (tester) async {
    final directory = Directory.systemTemp.createTempSync('nest_group_e2e');
    addTearDown(() => directory.deleteSync(recursive: true));
    final milk = find.widgetWithText(ShoppingItemTile, '우유');
    final egg = find.widgetWithText(ShoppingItemTile, '계란');

    final app = await tester.openApp(directory);
    final database = await app.read(appDatabaseProvider.future);
    Future<int> serverRows() async =>
        (await database.select(database.cachedProfiles).get()).length +
        (await database.select(database.syncedGroups).get()).length +
        (await database.select(database.syncedGroupMembers).get()).length +
        (await database.select(database.syncedProfiles).get()).length;

    await tester.enterText(byName('shopping.input.name'), '우유');
    await tester.tap(byName('shopping.input.add'));
    await tester.pumpUntilFound(milk);

    await tester.tap(byName('shopping.openGroups'));
    await tester.signInThroughUi();
    await tester.pumpUntilFound(byName('groups.empty'));
    await tester.tapWhenFound('groups.create');
    await tester.pumpUntilFound(byName('groupName.field'));
    await tester.enterText(byName('groupName.field'), '우리집');
    await tester.tap(byName('groupName.submit'));
    await tester.tapWhenFound('group.invite.show');
    await tester.pumpUntilFound(byName('group.invite.code'));
    final code = tester.widget<Text>(byName('group.invite.code')).data!;
    expect(code, matches(RegExp(r'^[0-9A-Z]{4}-[0-9A-Z]{4}$')));
    // 내 이름 사본과, 동기화된 그룹·구성원·프로필.
    expect(await serverRows(), 4);

    // 코드 시트를 닫고 그룹 장보기에 하나를 넣는다. 로그아웃이 전송을 기다린다.
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();
    await tester.tapWhenFound('group.openShopping');
    await tester.pumpUntilFound(find.text('우리집'));
    expect(milk, findsNothing);
    await tester.enterText(byName('shopping.input.name'), '계란');
    await tester.tap(byName('shopping.input.add'));
    await tester.pumpUntilFound(egg);

    await tester.openAccount();
    await tester.tapWhenFound('account.signOut');
    await tester.pumpUntilFound(byName('auth.email'));
    expect(await serverRows(), 0);

    await tester.signInThroughUi(name: '아빠', destination: 'account.name');
    await tester.pageBack();
    await tester.pumpUntilFound(byName('groups.empty'));
    expect(find.text('우리집'), findsNothing);
    await tester.tapWhenFound('groups.join');
    await tester.pumpUntilFound(byName('join.code'));
    await tester.enterText(byName('join.code'), code.toLowerCase());
    await tester.tap(byName('join.submit'));
    await tester.pumpUntilFound(byName('group.screen'));
    expect(find.widgetWithText(AppBar, '우리집'), findsOneWidget);
    expect(find.byType(MemberTile), findsNWidgets(2));
    expect(byName('group.leave'), findsOneWidget);
    expect(await database.select(database.syncedGroups).get(), hasLength(1));

    await tester.tapWhenFound('group.openShopping');
    await tester.pumpUntilFound(egg);
    expect(milk, findsNothing);
    await tester.tapWhenFound('shopping.listSwitcher');
    await tester.tapWhenFound('shopping.list.device');
    await tester.pumpUntilFound(milk);
    expect(egg, findsNothing);
    await tester.closeApp(app);
  });
}
