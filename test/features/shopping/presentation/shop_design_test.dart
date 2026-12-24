import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/presentation/widgets/celebration_card.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';

import '../../../support/fake_list_directory.dart';
import '../../../support/fake_shopping_repository.dart';
import '../../../support/pump_app.dart';

ShoppingItem _item(String id, {bool isChecked = false}) => ShoppingItem(
  id: id,
  name: '물건 $id',
  updatedAt: DateTime.utc(2026, 12, 24),
  checkedAt: isChecked ? DateTime.utc(2026, 12, 24) : null,
);

double basketScale(WidgetTester tester) => tester
    .widget<ScaleTransition>(
      find.descendant(
        of: find.byType(CelebrationCard),
        matching: find.byType(ScaleTransition),
      ),
    )
    .scale
    .value;

void main() {
  void usePhone(WidgetTester tester, {bool reduceMotion = false}) {
    tester.view
      ..physicalSize = const Size(393 * 3, 852 * 3)
      ..devicePixelRatio = 3
      ..padding = const FakeViewPadding(top: 59 * 3, bottom: 34 * 3);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: reduceMotion);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  Future<void> open(WidgetTester tester, List<ShoppingItem> items) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: shoppingOverrides(FakeShoppingRepository(items: items)),
        child: const NestApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('남은 수를 보이고, 마지막 물건을 담으면 축하한다', (tester) async {
    usePhone(tester);
    await open(tester, [_item('1'), _item('2', isChecked: true)]);
    expect(find.text('1개만 더 담으면 끝!'), findsOneWidget);
    expect(find.byType(CelebrationCard), findsNothing);

    await tester.tap(find.byType(Checkbox).first);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.text('다 담았어요!'), findsOneWidget);
    expect(basketScale(tester), lessThan(1));
    await tester.pumpAndSettle();
    expect(basketScale(tester), 1);
    expect(find.text('장보기 2개 완료'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('이미 다 담긴 목록과 동작 줄이기에서는 움직이지 않는다', (tester) async {
    usePhone(tester, reduceMotion: true);
    await open(tester, [_item('1')]);
    await tester.tap(find.byType(Checkbox));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(basketScale(tester), 1);

    await tester.pumpWidget(const SizedBox());
    await open(tester, [_item('1', isChecked: true)]);
    expect(
      tester.widget<CelebrationCard>(find.byType(CelebrationCard)).isJustDone,
      isFalse,
    );
  });

  testWidgets('남은 물건을 지워서 끝나면 축하가 움직이지 않는다', (tester) async {
    usePhone(tester);
    await open(tester, [_item('1'), _item('2', isChecked: true)]);
    await tester.drag(find.text('물건 1'), const Offset(-600, 0));
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byType(CelebrationCard).evaluate().isNotEmpty) {
        expect(basketScale(tester), 1);
      }
    }
    expect(find.byType(CelebrationCard), findsOneWidget);
  });

  testWidgets('스크롤로 다시 나타난 축하는 움직이지 않는다', (tester) async {
    usePhone(tester);
    await open(tester, [
      _item('0'),
      for (var i = 1; i < 40; i++) _item('$i', isChecked: true),
    ]);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    final first = tester.state(find.byType(CelebrationCard));
    await tester.drag(shoppingScrollable, const Offset(0, -2500));
    await tester.pumpAndSettle();
    expect(find.byType(CelebrationCard), findsNothing);
    await tester.drag(shoppingScrollable, const Offset(0, 3000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.state(find.byType(CelebrationCard)), isNot(same(first)));
    expect(basketScale(tester), 1);
    await tester.pumpAndSettle();
  });

  testWidgets('iOS 에서 상태 표시줄을 누르면 맨 위로 간다', (tester) async {
    usePhone(tester);
    await open(tester, [for (var i = 0; i < 30; i++) _item('$i')]);
    await tester.drag(shoppingScrollable, const Offset(0, -1200));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(shoppingScrollable).position;
    expect(position.pixels, greaterThan(300));
    final context = tester.element(find.byKey(const Key('shopping.scroll')));
    expect(PrimaryScrollController.of(context).position, same(position));
  });

  testWidgets('담은 물건은 아래로 옮겨도 같은 위젯이다', (tester) async {
    usePhone(tester);
    await open(tester, [_item('1'), _item('2'), _item('3')]);
    State thumb() => tester.state(
      find.descendant(
        of: find.widgetWithText(ShoppingItemTile, '물건 1'),
        matching: find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString() == 'ItemThumb',
        ),
      ),
    );
    final before = thumb();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(thumb(), same(before));
  });

  testWidgets('목록을 내리면 가게가 접히고 간판과 그룹 버튼은 남는다', (tester) async {
    usePhone(tester);
    await open(tester, [for (var i = 0; i < 30; i++) _item('$i')]);
    double firstTop() =>
        tester.getTopLeft(find.byType(ShoppingItemTile).first).dy;
    expect(firstTop(), greaterThan(300));

    await tester.drag(shoppingScrollable, const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(find.text('장보기').hitTestable(), findsOneWidget);
    expect(
      find.byKey(const Key('shopping.openGroups')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('키보드가 뜨면 가게를 접어 물건 자리를 남긴다', (tester) async {
    usePhone(tester);
    await open(tester, [_item('1')]);
    double top() => tester.getTopLeft(find.byType(ShoppingItemTile)).dy;
    final before = top();
    tester.view.viewInsets = const FakeViewPadding(bottom: 336 * 3);
    await tester.pumpAndSettle();
    expect(top(), lessThan(before - 100));
    expect(
      find.byKey(const Key('shopping.input.name')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
