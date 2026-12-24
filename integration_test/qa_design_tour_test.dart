import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';

import '../test_backend/support/backend.dart';
import '../test_backend/support/device.dart';
import 'support/account_app.dart';
import 'support/pump_until.dart';

/// 디자인 확인: 가족 세 명이 쓰는 화면을 차례로 연다. `QA SHOT` 을 찍은 뒤 3초
/// 멈추므로 호스트에서 `xcrun simctl io <기기> screenshot` 으로 남길 수 있다.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('화면을 차례로 연다', (tester) async {
    final directory = Directory.systemTemp.createTempSync('nest_design');
    addTearDown(() => directory.deleteSync(recursive: true));
    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      debugPrint('QA SHOT $name');
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    final app = await tester.openApp(directory);
    await shot('01_empty');
    await tester.tap(byName('shopping.openGroups'));
    await tester.pumpUntilFound(byName('auth.email'));
    await shot('02_sign_in');
    await tester.signInThroughUi();
    await shot('03_groups_empty');
    await tester.tapWhenFound('groups.create');
    await tester.pumpUntilFound(byName('groupName.field'));
    await tester.enterText(byName('groupName.field'), '우리집');
    await shot('04_group_name');
    await tester.tap(byName('groupName.submit'));
    await tester.tapWhenFound('group.house.invite');
    await tester.pumpUntilFound(byName('group.invite.code'));
    final code = tester
        .widget<Text>(byName('group.invite.code'))
        .data!
        .replaceAll('-', '');
    final dad = await Device.open();
    await dad.signIn('아빠');
    expect(await join(dad.user, code), 'joined');
    final kid = await Device.open();
    await kid.signIn('민수');
    expect(await join(kid.user, code), 'joined');
    await dad.waitUntil(() async => await dad.count('groups') == 1);
    final groupId = (await dad.rows('groups')).single['id']! as String;
    await tester.pumpUntilFound(byName('group.member.${kid.user.id}'));
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, 900),
    );
    await shot('05_house');
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -900),
    );
    await shot('06_members');

    await tester.tapWhenFound('group.openShopping');
    await tester.pumpUntilFound(byName('shopping.listSwitcher'));
    for (final (name, quantity) in const [
      ('휴지', '1묶음'),
      ('식빵', ''),
      ('계란', '30구'),
      ('두부', '1모'),
      ('대파', '1단'),
      ('우유', '1L'),
      ('딸기', '2팩'),
    ]) {
      await tester.enterText(byName('shopping.input.name'), name);
      await tester.enterText(byName('shopping.input.quantity'), quantity);
      await tester.tap(byName('shopping.input.add'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
    }
    await shot('07_keyboard');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    Finder tile(String name) => find.widgetWithText(ShoppingItemTile, name);
    Future<void> bring(String name) async {
      await tester.scrollUntilVisible(
        tile(name),
        120,
        scrollable: find
            .descendant(
              of: byName('shopping.scroll'),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
    }

    Future<void> check(String name) async {
      await bring(name);
      await tester.tap(
        find.descendant(of: tile(name), matching: find.byType(Checkbox)),
      );
      await tester.pumpAndSettle();
    }

    Future<void> assign(String name, String userId) async {
      await bring(name);
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      await tester.tapWhenFound('shopping.assignee.$userId');
      await tester.pumpAndSettle();
      if (name == '딸기') await shot('08_edit');
      await tester.tapWhenFound('shopping.edit.save');
      await tester.pumpAndSettle();
    }

    await assign('우유', dad.user.id);
    await assign('딸기', kid.user.id);
    await check('휴지');
    await check('식빵');
    await tester.drag(byName('shopping.scroll'), const Offset(0, 1500));
    await shot('09_list');
    await tester.drag(byName('shopping.scroll'), const Offset(0, -260));
    await shot('10_collapsed');
    await tester.drag(byName('shopping.scroll'), const Offset(0, 1500));
    await tester.pumpAndSettle();
    await tester.tap(byName('shopping.listSwitcher'));
    await shot('11_switcher');
    await tester.tapAt(const Offset(200, 60));
    await tester.pumpAndSettle();
    for (final name in ['계란', '두부', '대파', '우유', '딸기']) {
      await check(name);
    }
    await tester.drag(byName('shopping.scroll'), const Offset(0, 1500));
    await shot('12_done');
    await dad.waitUntil(
      () async =>
          (await dad.items(groupId)).where((item) => item.isChecked).length ==
          7,
    );

    await tester.tap(byName('shopping.openGroups'));
    await tester.pumpUntilFound(byName('groups.item.$groupId'));
    await shot('13_groups');
    await tester.tap(byName('groups.openAccount'));
    await tester.pumpUntilFound(byName('account.name'));
    await shot('14_account');
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await shot('15_account_2x');
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await tester.closeApp(app);
  });
}
