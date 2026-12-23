import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/features/shopping/domain/group_shopping_repository.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';

import '../../../support/fake_list_directory.dart';
import '../../../support/fake_shopping_repository.dart';

const GroupListOption _home = GroupListOption(
  groupId: 'g1',
  name: '우리집',
  members: [
    ListMember(userId: 'a', displayName: '엄마'),
    ListMember(userId: 'b', displayName: '아빠'),
  ],
);

ShoppingItem _item(String id, String name) =>
    ShoppingItem(id: id, name: name, updatedAt: DateTime.utc(2026, 12, 22));

Finder _key(String value) => find.byKey(Key(value));

void main() {
  late FakeShoppingRepository device;
  late FakeShoppingRepository group;
  late FakeListDirectory directory;

  setUp(() {
    device = FakeShoppingRepository(items: [_item('d', '휴지')]);
    group = FakeShoppingRepository(items: [_item('g', '우유')]);
    directory = FakeListDirectory(
      const ShoppingLists(current: GroupList('g1'), groups: [_home]),
    );
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: shoppingOverrides(
          device,
          directory: directory,
          byGroup: {'g1': group},
        ),
        child: const NestApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('그룹이 없으면 고르기를 보이지 않는다', (tester) async {
    directory.lists = const ShoppingLists(current: DeviceList());
    await open(tester);
    expect(find.text('장보기'), findsOneWidget);
    expect(_key('shopping.listSwitcher'), findsNothing);
    expect(find.text('휴지'), findsOneWidget);
  });

  testWidgets('목록을 바꾸면 내용이 바뀌고 입력하던 글자는 남는다', (tester) async {
    await open(tester);
    expect(find.text('우리집'), findsOneWidget);
    expect(find.text('우유'), findsOneWidget);
    expect(find.text('휴지'), findsNothing);
    await tester.enterText(_key('shopping.input.name'), '계란');

    await tester.tap(_key('shopping.listSwitcher'));
    await tester.pumpAndSettle();
    expect(find.text('구성원 2명과 함께 써요'), findsOneWidget);
    await tester.tap(_key('shopping.list.device'));
    await tester.pumpAndSettle();

    expect(directory.selected, [const DeviceList()]);
    expect(find.text('휴지'), findsOneWidget);
    expect(find.text('우유'), findsNothing);
    expect(find.text('계란'), findsOneWidget);

    await tester.tap(_key('shopping.input.add'));
    await tester.pumpAndSettle();
    expect(device.visible.map((item) => item.name), ['계란', '휴지']);
    expect(group.addCalls, 0);
  });

  testWidgets('목록이 바뀌면 이전 목록의 실행 취소가 사라진다', (tester) async {
    await open(tester);
    await tester.drag(find.text('우유'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('실행 취소'), findsOneWidget);
    await directory.select(const DeviceList());
    await tester.pumpAndSettle();
    expect(find.text('실행 취소'), findsNothing);
  });

  testWidgets('보던 그룹이 사라지면 입력을 지키고 확인할 때까지 알린다', (tester) async {
    await open(tester);
    await tester.enterText(_key('shopping.input.name'), '계란');
    directory.lists = const ShoppingLists(current: DeviceList(), isLost: true);
    await tester.pumpAndSettle();
    expect(find.text('계란'), findsOneWidget);
    expect(find.text('휴지'), findsOneWidget);
    expect(_key('shopping.lost.dismiss'), findsOneWidget);

    await tester.tap(_key('shopping.lost.dismiss'));
    await tester.pumpAndSettle();
    expect(_key('shopping.lost.dismiss'), findsNothing);
  });

  testWidgets('누르는 순간 그룹이 사라졌으면 저장하지 않고 글자를 남긴다', (tester) async {
    group.writeError = const ShoppingListGoneException();
    await open(tester);
    await tester.enterText(_key('shopping.input.name'), '계란');
    await tester.tap(_key('shopping.input.add'));
    await tester.pumpAndSettle();
    expect(find.text('이 그룹을 더 볼 수 없어 저장하지 않았어요'), findsOneWidget);
    expect(find.text('계란'), findsOneWidget);
    expect(device.addCalls, 0);
  });

  testWidgets('작은 화면과 2배 글자에서도 넘치지 않고 누를 수 있다', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.view
      ..physicalSize = const Size(640, 1136)
      ..devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    directory.lists = ShoppingLists(
      current: const GroupList('g1'),
      groups: [_home.copyWith(name: '아주 긴 이름을 가진 우리 가족 그룹')],
      isLost: true,
    );
    await open(tester);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });
}
