import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';

import '../../../support/fake_device_list_importer.dart';
import '../../../support/fake_list_directory.dart';
import '../../../support/fake_shopping_repository.dart';
import '../../../support/fake_sync_engine.dart';
import '../../../support/pump_app.dart';

/// 3c QA: 정원이 찬 그룹(20명, 이름 20자)과 긴 그룹 이름을 작은 화면에서 본다.
void main() {
  final members = [
    for (var i = 0; i < 20; i++)
      ListMember(userId: 'u$i', displayName: '가나다라마바사아자차카타파하가나다라$i'),
  ];
  final group = GroupListOption(
    groupId: 'g1',
    name: '아주아주긴우리집이름' * 3,
    members: members,
  );

  Finder key(String value) => find.byKey(Key(value));

  for (final scale in [1.0, 2.0]) {
    testWidgets('320x568, 글자 $scale배에서 안내와 담당자 고르기가 넘치지 않는다', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view
        ..physicalSize = const Size(640, 1136)
        ..devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final shared = FakeShoppingRepository(
        items: [
          ShoppingItem(
            id: 'm',
            name: '우유',
            updatedAt: DateTime.utc(2026, 12, 24),
            assigneeId: 'u19',
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: shoppingOverrides(
            FakeShoppingRepository(),
            directory: FakeListDirectory(
              ShoppingLists(current: const GroupList('g1'), groups: [group]),
            ),
            byGroup: {'g1': shared},
            importer: FakeDeviceListImporter(count: 1000),
            engine: FakeSyncEngine(),
          ),
          child: const NestApp(),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> check() async {
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      expect(key('shopping.import'), findsOneWidget);
      await check();
      await tester.scrollUntilVisible(
        find.text('우유'),
        100,
        scrollable: shoppingScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('우유'));
      await tester.pumpAndSettle();
      await check();
      // 이름의 끝이 달라도 구분할 수 있어야 한다.
      final label = find.descendant(
        of: key('shopping.assignee.u19'),
        matching: find.byType(RichText),
      );
      final paragraph = tester.renderObject<RenderParagraph>(label.first);
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(
          baseOffset: 0,
          extentOffset: members.last.displayName.length,
        ),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      for (final box in boxes) {
        expect(box.right, lessThanOrEqualTo(paragraph.size.width + 1));
      }
      await tester.ensureVisible(key('shopping.edit.save'));
      await tester.pumpAndSettle();
      await tester.tap(key('shopping.edit.save'));
      await tester.pumpAndSettle();
      expect(key('shopping.edit.save'), findsNothing);
      expect(shared.assigned, isEmpty);
      semantics.dispose();
    });
  }
}
