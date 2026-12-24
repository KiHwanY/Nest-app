import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/core/time/clock.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../test_backend/support/backend.dart';
import '../test_backend/support/device.dart';
import 'support/account_app.dart';
import 'support/pump_until.dart';

const _total = 300;

/// 3c QA: 물건 300개 가져오기, 접은 뒤 목록 고르기에서 가져오기, 담당자 지정과
/// 담당자가 내보내졌을 때의 화면. `QA SHOT` 을 찍은 뒤 4초 멈추므로 호스트에서
/// `xcrun simctl io <기기> screenshot` 으로 화면을 남길 수 있다.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('300개를 가져오고 담당자를 정한다', (tester) async {
    final directory = Directory.systemTemp.createTempSync('nest_qa_import');
    addTearDown(() => directory.deleteSync(recursive: true));

    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      debugPrint('QA SHOT $name');
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<int> elapsedUntil(bool Function() isDone) async {
      final watch = Stopwatch()..start();
      while (!isDone() && watch.elapsed < const Duration(seconds: 60)) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(isDone(), isTrue);
      return watch.elapsedMilliseconds;
    }

    final app = await tester.openApp(directory);
    final database = await app.read(appDatabaseProvider.future);
    final device = DriftShoppingRepository(
      database,
      UuidV7IdGenerator(),
      const SystemClock(),
    );
    await database.transaction(() async {
      for (var i = 0; i < _total; i++) {
        await device.add(ShoppingItemInput.parse(name: '물건 $i'));
      }
    });

    await tester.tap(byName('shopping.openGroups'));
    await tester.signInThroughUi();
    await tester.tapWhenFound('groups.create');
    await tester.pumpUntilFound(byName('groupName.field'));
    await tester.enterText(byName('groupName.field'), '우리집');
    await tester.tap(byName('groupName.submit'));
    await tester.tapWhenFound('group.invite.show');
    await tester.pumpUntilFound(byName('group.invite.code'));
    final code = tester
        .widget<Text>(byName('group.invite.code'))
        .data!
        .replaceAll('-', '');
    final b = await Device.open();
    await b.signIn('아빠');
    expect(await join(b.user, code), 'joined');
    final c = await Device.open();
    await c.signIn('가나다라마바사아자차카타파하가나다라마바');
    expect(await join(c.user, code), 'joined');
    await b.waitUntil(() async => await b.count('groups') == 1);
    final groupId = (await b.rows('groups')).single['id']! as String;
    await tester.tapAt(const Offset(200, 40));
    await tester.pumpAndSettle();

    await tester.tapWhenFound('group.openShopping');
    await tester.pumpUntilFound(byName('shopping.import'));
    FocusManager.instance.primaryFocus?.unfocus();
    await shot('card');
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await shot('card_2x');
    tester.platformDispatcher.clearTextScaleFactorTestValue();

    await tester.tapWhenFound('shopping.import.dismiss');
    await elapsedUntil(() => byName('shopping.import').evaluate().isEmpty);
    await tester.tapWhenFound('shopping.listSwitcher');
    await shot('switcher');
    await tester.tap(byName('shopping.list.import'));
    final shown = await elapsedUntil(
      () => find.text('$_total개를 추가했어요').evaluate().isNotEmpty,
    );
    final listed = await elapsedUntil(
      () => find.text('물건 ${_total - 1}').evaluate().isNotEmpty,
    );
    debugPrint('QA 화면 가져오기 $_total개: 안내 ${shown}ms, 목록 +${listed}ms');
    final arrival = Stopwatch()..start();
    await b.waitUntil(
      () async => await b.count('shopping_items') == _total,
      within: const Duration(seconds: 60),
    );
    debugPrint('QA 상대 도착까지 +${arrival.elapsedMilliseconds}ms');
    expect(
      await database.select(database.localShoppingItems).get(),
      hasLength(_total),
    );
    await shot('imported');

    await tester.tap(find.text('물건 ${_total - 1}'));
    await shot('sheet');
    await tester.tap(byName('shopping.edit.name'));
    await shot('sheet_keyboard');
    FocusManager.instance.primaryFocus?.unfocus();
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await shot('sheet_2x');
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await tester.pumpAndSettle();
    await tester.tapWhenFound('shopping.assignee.${b.user.id}');
    await tester.tapWhenFound('shopping.edit.save');
    await tester.pumpUntilFound(find.text('아빠가 살게요'));
    await tester.tap(find.text('물건 ${_total - 2}'));
    await tester.pumpAndSettle();
    await tester.tapWhenFound('shopping.assignee.${c.user.id}');
    await tester.tapWhenFound('shopping.edit.save');
    await tester.pumpUntilFound(
      find.descendant(
        of: find.byType(ShoppingItemTile),
        matching: find.textContaining('가나다'),
      ),
    );
    await shot('assigned');
    await b.waitUntil(
      () async =>
          (await b.items(groupId)).any((item) => item.assigneeId == b.user.id),
    );

    // 담당자가 내보내지면 이 화면에서 이름이 사라진다.
    await Supabase.instance.client.rpc<Object?>(
      'remove_member',
      params: {'group_id': groupId, 'user_id': b.user.id},
    );
    final cleared = await elapsedUntil(
      () => find.text('아빠가 살게요').evaluate().isEmpty,
    );
    debugPrint('QA 내보낸 뒤 담당자 표시가 사라지기까지 ${cleared}ms');
    await shot('cleared');

    await tester.closeApp(app);
  });
}
