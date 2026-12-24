import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';

import '../../../support/fake_device_list_importer.dart';
import '../../../support/fake_list_directory.dart';
import '../../../support/fake_shopping_repository.dart';
import '../../../support/fake_sync_engine.dart';
import '../../../support/pump_app.dart';

const GroupListOption _home = GroupListOption(
  groupId: 'g1',
  name: '우리집',
  members: [
    ListMember(userId: 'a', displayName: '엄마'),
    ListMember(userId: 'b', displayName: '아빠'),
  ],
);

Finder _key(String value) => find.byKey(Key(value));

void main() {
  late FakeShoppingRepository shared;
  late FakeListDirectory directory;
  late FakeDeviceListImporter importer;
  late FakeSyncEngine engine;

  ShoppingItem milk({String? assigneeId}) => ShoppingItem(
    id: 'm',
    name: '우유',
    quantity: '2개',
    updatedAt: DateTime.utc(2026, 12, 24),
    assigneeId: assigneeId,
  );

  setUp(() {
    shared = FakeShoppingRepository(items: [milk(assigneeId: 'a')]);
    directory = FakeListDirectory(
      const ShoppingLists(current: GroupList('g1'), groups: [_home]),
    );
    importer = FakeDeviceListImporter();
    engine = FakeSyncEngine();
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: shoppingOverrides(
          FakeShoppingRepository(),
          directory: directory,
          byGroup: {'g1': shared},
          importer: importer,
          engine: engine,
        ),
        child: const NestApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(_key('shopping.edit.save'));
    await tester.pumpAndSettle();
  }

  group('담당자', () {
    testWidgets('목록과 체크박스 라벨에 이름을 보인다', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      expect(find.text('엄마가 살게요'), findsOneWidget);
      expect(
        tester.widget<Checkbox>(find.byType(Checkbox)).semanticLabel,
        '우유, 2개, 담당 엄마',
      );
      semantics.dispose();
    });

    testWidgets('고르고, 다시 비운다', (tester) async {
      await open(tester);
      await tester.tap(find.text('우유'));
      await tester.pumpAndSettle();
      await tester.tap(_key('shopping.assignee.b'));
      await save(tester);
      expect(find.text('아빠가 살게요'), findsOneWidget);

      await tester.tap(find.text('우유'));
      await tester.pumpAndSettle();
      await tester.tap(_key('shopping.assignee.none'));
      await save(tester);
      expect(find.textContaining('담당'), findsNothing);
      expect(shared.assigned, [('m', 'b'), ('m', null)]);
    });

    testWidgets('건드리지 않고 저장하면 담당자를 쓰지 않는다', (tester) async {
      await open(tester);
      await tester.tap(find.text('우유'));
      await tester.pumpAndSettle();
      await save(tester);
      expect(shared.assigned, isEmpty);
    });

    testWidgets('담당자만 바꾸면 그사이 바뀐 이름을 되돌리지 않는다', (tester) async {
      await open(tester);
      await tester.tap(find.text('우유'));
      await tester.pumpAndSettle();
      await shared.edit('m', ShoppingItemInput.parse(name: '저지방 우유'));
      await tester.pumpAndSettle();
      await tester.tap(_key('shopping.assignee.b'));
      await save(tester);
      expect(shared.visible.single.name, '저지방 우유');
      expect(shared.visible.single.assigneeId, 'b');
    });

    testWidgets('처음 담당자로 되돌리면 그사이 바뀐 담당자를 덮지 않는다', (tester) async {
      await open(tester);
      await tester.tap(find.text('우유'));
      await tester.pumpAndSettle();
      await shared.setAssignee('m', 'b');
      await tester.pumpAndSettle();
      await tester.tap(_key('shopping.assignee.none'));
      await tester.pump();
      await tester.tap(_key('shopping.assignee.a'));
      await save(tester);
      expect(shared.visible.single.assigneeId, 'b');
    });

    testWidgets('저장하지 못하면 이름도 담당자도 그대로다', (tester) async {
      await open(tester);
      await tester.tap(find.text('우유'));
      await tester.pumpAndSettle();
      await tester.enterText(_key('shopping.edit.name'), '두유');
      await tester.tap(_key('shopping.assignee.b'));
      shared.writeError = Exception('쓰기 실패');
      await save(tester);
      expect(_key('shopping.edit.save'), findsOneWidget);
      expect(shared.visible.single.name, '우유');
      expect(shared.assigned, isEmpty);
    });

    testWidgets('나간 사람이 맡았으면 담당자가 없는 것으로 보인다', (tester) async {
      shared = FakeShoppingRepository(items: [milk(assigneeId: '나간 사람')]);
      await open(tester);
      expect(find.textContaining('담당'), findsNothing);
      await tester.tap(find.text('우유'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ChoiceChip>(_key('shopping.assignee.none')).selected,
        isTrue,
      );
    });

    testWidgets('이 휴대폰 목록에서는 고를 수 없다', (tester) async {
      directory.lists = const ShoppingLists(
        current: DeviceList(),
        groups: [_home],
      );
      await open(tester);
      await tester.enterText(_key('shopping.input.name'), '휴지');
      await tester.tap(_key('shopping.input.add'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('휴지'));
      await tester.pumpAndSettle();
      expect(_key('shopping.edit.save'), findsOneWidget);
      expect(_key('shopping.assignee.none'), findsNothing);
    });
  });

  group('가져오기', () {
    setUp(() => importer = FakeDeviceListImporter(count: 3));

    testWidgets('확인해야 가져오고, 끝나면 안내가 사라진다', (tester) async {
      await open(tester);
      expect(find.text("이 휴대폰의 물건 3개를 '우리집'에 추가할까요?"), findsOneWidget);
      expect(importer.imported, isEmpty);
      await tester.tap(_key('shopping.import.confirm'));
      await tester.pumpAndSettle();
      expect(importer.imported, ['g1']);
      expect(find.text('3개를 추가했어요'), findsOneWidget);
      expect(_key('shopping.import'), findsNothing);
    });

    testWidgets('빈 그룹 목록에서도 물어본다', (tester) async {
      shared = FakeShoppingRepository();
      await open(tester);
      expect(_key('shopping.import'), findsOneWidget);
      expect(_key('shopping.empty'), findsOneWidget);
    });

    testWidgets('접어도 목록 고르기에서 가져올 수 있다', (tester) async {
      await open(tester);
      await tester.tap(_key('shopping.import.dismiss'));
      await tester.pumpAndSettle();
      expect(_key('shopping.import'), findsNothing);

      await tester.tap(_key('shopping.listSwitcher'));
      await tester.pumpAndSettle();
      await tester.tap(_key('shopping.list.import'));
      await tester.pumpAndSettle();
      expect(importer.imported, ['g1']);
      expect(find.text('3개를 추가했어요'), findsOneWidget);
    });

    testWidgets('결과를 알려도 지운 항목의 실행 취소가 남는다', (tester) async {
      await open(tester);
      await tester.drag(find.text('우유'), const Offset(-600, 0));
      await tester.pumpAndSettle();
      await tester.tap(_key('shopping.import.confirm'));
      await tester.pumpAndSettle();
      expect(importer.imported, ['g1']);
      await tester.tap(find.text('실행 취소'));
      await tester.pumpAndSettle();
      expect(find.text('우유'), findsOneWidget);
    });

    testWidgets('긴 목록을 내렸다 올려도 안내가 튀지 않는다', (tester) async {
      shared = FakeShoppingRepository(
        items: [
          for (var i = 0; i < 80; i++)
            ShoppingItem(
              id: '$i',
              name: '물건 $i',
              updatedAt: DateTime.utc(2026, 12, 24),
            ),
        ],
      );
      await open(tester);
      final position = tester
          .state<ScrollableState>(shoppingScrollable)
          .position;
      Future<void> scrollTo(double offset) async {
        position.jumpTo(offset);
        await tester.pumpAndSettle();
      }

      await scrollTo(2000);
      expect(_key('shopping.import'), findsNothing);
      while (position.pixels > 0) {
        final target = position.pixels > 40 ? position.pixels - 40 : 0.0;
        await scrollTo(target);
        expect(position.pixels, target);
      }
      expect(_key('shopping.import'), findsOneWidget);
    });

    testWidgets('실패하면 알리고 안내를 남긴다', (tester) async {
      importer.importError = Exception('쓰기 실패');
      await open(tester);
      await tester.tap(_key('shopping.import.confirm'));
      await tester.pumpAndSettle();
      expect(find.text('추가하지 못했어요'), findsOneWidget);
      expect(_key('shopping.import'), findsOneWidget);
    });

    testWidgets('다 받기 전과 이 휴대폰 목록에서는 묻지 않는다', (tester) async {
      engine.state = FakeSyncEngine.synced.copyWith(hasSynced: false);
      await open(tester);
      expect(_key('shopping.import'), findsNothing);
      engine.state = FakeSyncEngine.synced;
      await tester.pumpAndSettle();
      expect(_key('shopping.import'), findsOneWidget);
      await directory.select(const DeviceList());
      await tester.pumpAndSettle();
      expect(_key('shopping.import'), findsNothing);
    });
  });

  testWidgets('작은 화면에서 글자를 2배로 키워도 넘치지 않는다', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.view
      ..physicalSize = const Size(640, 1136)
      ..devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    importer = FakeDeviceListImporter(count: 123);
    await open(tester);
    Future<void> check() async {
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    }

    await check();
    await tester.scrollUntilVisible(
      find.text('우유'),
      100,
      scrollable: shoppingScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('우유'));
    await tester.pumpAndSettle();
    expect(_key('shopping.assignee.b'), findsOneWidget);
    await check();
    semantics.dispose();
  });
}
