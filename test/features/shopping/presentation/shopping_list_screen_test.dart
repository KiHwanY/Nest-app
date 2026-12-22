import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';

import '../../../support/fake_shopping_repository.dart';

final DateTime _time = DateTime.utc(2026, 12, 22, 9);
final Finder _nameInput = find.byKey(const Key('shopping.input.name'));
final Finder _addButton = find.byKey(const Key('shopping.input.add'));
final Finder _tiles = find.byType(ShoppingItemTile);

ShoppingItem _item(String id, String name, {bool checked = false}) =>
    ShoppingItem(
      id: id,
      name: name,
      updatedAt: _time,
      checkedAt: checked ? _time : null,
    );

void main() {
  Future<void> pumpApp(
    WidgetTester tester,
    FakeShoppingRepository repository,
  ) => tester.pumpWidget(
    ProviderScope(
      overrides: [
        shoppingRepositoryProvider.overrideWith((ref) async => repository),
      ],
      child: const NestApp(),
    ),
  );

  Future<void> swipeAway(WidgetTester tester, String name) =>
      tester.drag(find.text(name), const Offset(-600, 0));

  group('상태', () {
    testWidgets('첫 값이 오기 전에는 진행 표시를 보여준다', (tester) async {
      await pumpApp(tester, FakeShoppingRepository()..neverEmits = true);
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('항목이 없으면 빈 상태를 보여준다', (tester) async {
      await pumpApp(tester, FakeShoppingRepository());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('shopping.empty')), findsOneWidget);
    });

    testWidgets('오류 화면에서 다시 시도하면 목록이 나온다', (tester) async {
      final repository = FakeShoppingRepository(items: [_item('1', '우유')])
        ..watchError = Exception('열기 실패');
      await pumpApp(tester, repository);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shopping.error')), findsOneWidget);

      repository.watchError = null;
      await tester.tap(find.byKey(const Key('shopping.retry')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('shopping.error')), findsNothing);
      expect(find.text('우유'), findsOneWidget);
    });

    testWidgets('항목이 1,000개여도 보이는 만큼만 만든다', (tester) async {
      await pumpApp(
        tester,
        FakeShoppingRepository(
          items: [for (var i = 0; i < 1000; i++) _item('$i', '항목 $i')],
        ),
      );
      await tester.pumpAndSettle();

      expect(_tiles.evaluate().length, inExclusiveRange(0, 50));
    });
  });

  group('추가', () {
    testWidgets('추가하면 목록에 나오고 입력칸이 비며 포커스가 남는다', (tester) async {
      await pumpApp(tester, FakeShoppingRepository());
      await tester.pumpAndSettle();

      await tester.enterText(_nameInput, '우유');
      await tester.enterText(
        find.byKey(const Key('shopping.input.quantity')),
        '2개',
      );
      await tester.tap(_addButton);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(ShoppingItemTile, '우유'), findsOneWidget);
      expect(find.widgetWithText(ShoppingItemTile, '2개'), findsOneWidget);
      final field = tester.widget<TextField>(_nameInput);
      expect(field.controller!.text, isEmpty);
      expect(field.focusNode!.hasFocus, isTrue);
    });

    testWidgets('공백만 입력하면 안내하고 저장하지 않는다', (tester) async {
      final repository = FakeShoppingRepository();
      await pumpApp(tester, repository);
      await tester.pumpAndSettle();

      await tester.enterText(_nameInput, '   ');
      await tester.tap(_addButton);
      await tester.pumpAndSettle();

      expect(find.text('이름을 입력하세요'), findsOneWidget);
      expect(repository.addCalls, 0);
    });

    testWidgets('저장에 실패하면 알리고 입력한 글자를 남긴다', (tester) async {
      await pumpApp(
        tester,
        FakeShoppingRepository()..writeError = Exception('저장 실패'),
      );
      await tester.pumpAndSettle();

      await tester.enterText(_nameInput, '우유');
      await tester.tap(_addButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('저장하지 못했어요'), findsOneWidget);
      expect(find.widgetWithText(TextField, '우유'), findsOneWidget);
    });
  });

  testWidgets('체크하면 완료 구역으로 옮기고, 다시 누르면 돌아온다', (tester) async {
    await pumpApp(tester, FakeShoppingRepository(items: [_item('1', '우유')]));
    await tester.pumpAndSettle();
    expect(find.text('완료 1'), findsNothing);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('완료 1'), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('완료 1'), findsNothing);
  });

  testWidgets('항목을 눌러 이름과 수량을 고친다', (tester) async {
    await pumpApp(tester, FakeShoppingRepository(items: [_item('1', '우유')]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('우유'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('shopping.edit.name')), '두유');
    await tester.enterText(
      find.byKey(const Key('shopping.edit.quantity')),
      '3개',
    );
    await tester.tap(find.byKey(const Key('shopping.edit.save')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('shopping.edit.name')), findsNothing);
    expect(find.widgetWithText(ShoppingItemTile, '두유'), findsOneWidget);
    expect(find.widgetWithText(ShoppingItemTile, '3개'), findsOneWidget);
  });

  testWidgets('수정 창에서 삭제하고 되돌린다', (tester) async {
    await pumpApp(tester, FakeShoppingRepository(items: [_item('1', '우유')]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('우유'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shopping.edit.delete')));
    await tester.pumpAndSettle();
    expect(_tiles, findsNothing);

    await tester.tap(find.text('실행 취소'));
    await tester.pumpAndSettle();
    expect(find.text('우유'), findsOneWidget);
  });

  testWidgets('밀어서 삭제하면 DB 반영 전에도 오류 없이 사라진다', (tester) async {
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      FakeShoppingRepository(
        items: [_item('1', '우유'), _item('2', '계란')],
        emitDelay: const Duration(seconds: 3),
      ),
    );
    await tester.pumpAndSettle();

    await swipeAway(tester, '우유');
    await tester.pumpAndSettle();
    // 스트림이 반영되기 전에 다른 이유로 화면이 다시 그려지는 상황.
    tester.view.physicalSize = const Size(1600, 2000);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('우유'), findsNothing);
    expect(_tiles, findsOneWidget);

    await tester.tap(find.text('실행 취소'));
    await tester.pumpAndSettle();
    expect(find.text('우유'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    expect(find.text('우유'), findsOneWidget);
  });

  testWidgets('실행 취소에 실패하면 다시 시도할 수 있다', (tester) async {
    final repository = FakeShoppingRepository(items: [_item('1', '우유')]);
    await pumpApp(tester, repository);
    await tester.pumpAndSettle();
    await swipeAway(tester, '우유');
    await tester.pumpAndSettle();

    repository.writeError = Exception('저장 실패');
    await tester.tap(find.text('실행 취소'));
    await tester.pumpAndSettle();
    expect(find.text('저장하지 못했어요'), findsOneWidget);

    repository.writeError = null;
    await tester.tap(find.text('실행 취소'));
    await tester.pumpAndSettle();
    expect(find.text('우유'), findsOneWidget);
  });

  testWidgets('삭제에 실패하면 항목이 다시 나타난다', (tester) async {
    final repository = FakeShoppingRepository(items: [_item('1', '우유')]);
    await pumpApp(tester, repository);
    await tester.pumpAndSettle();

    repository.writeError = Exception('저장 실패');
    await swipeAway(tester, '우유');
    await tester.pumpAndSettle();

    expect(find.text('우유'), findsOneWidget);
    expect(find.text('저장하지 못했어요'), findsOneWidget);
  });

  testWidgets('완료 항목을 한꺼번에 비우고 모두 되돌린다', (tester) async {
    await pumpApp(
      tester,
      FakeShoppingRepository(
        items: [
          _item('1', '우유'),
          for (final name in ['계란', '두부', '양파'])
            _item(name, name, checked: true),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('완료 3'), findsOneWidget);

    await tester.tap(find.byKey(const Key('shopping.clearChecked')));
    await tester.pumpAndSettle();
    expect(_tiles, findsOneWidget);
    expect(find.textContaining('완료 3'), findsNothing);

    await tester.tap(find.text('실행 취소'));
    await tester.pumpAndSettle();
    expect(find.text('완료 3'), findsOneWidget);
    expect(_tiles, findsNWidgets(4));
  });

  testWidgets('실행 취소 알림은 저절로 사라진다', (tester) async {
    await pumpApp(tester, FakeShoppingRepository(items: [_item('1', '우유')]));
    await tester.pumpAndSettle();

    await swipeAway(tester, '우유');
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('스크린 리더를 쓰면 실행 취소 알림이 남아 있다', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpApp(tester, FakeShoppingRepository(items: [_item('1', '우유')]));
    await tester.pumpAndSettle();

    await swipeAway(tester, '우유');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();

    expect(find.text('실행 취소'), findsOneWidget);
  });

  testWidgets('삭제 직후 다른 쓰기가 실패해도 실행 취소할 수 있다', (tester) async {
    final repository = FakeShoppingRepository(
      items: [_item('1', '우유'), _item('2', '계란')],
    );
    await pumpApp(tester, repository);
    await tester.pumpAndSettle();
    await swipeAway(tester, '우유');
    await tester.pumpAndSettle();

    repository.writeError = Exception('저장 실패');
    await tester.enterText(find.byKey(const Key('shopping.input.name')), '두부');
    await tester.tap(find.byKey(const Key('shopping.input.add')));
    await tester.pumpAndSettle();
    expect(find.text('저장하지 못했어요'), findsOneWidget);
    expect(find.text('실행 취소'), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('저장하지 못했어요'), findsNWidgets(2));

    repository.writeError = null;
    await tester.tap(find.text('실행 취소'));
    await tester.pumpAndSettle();
    expect(find.text('우유'), findsOneWidget);

    // 이미 쓴 실행 취소는 다음 오류 안내에 다시 나오지 않는다.
    repository.writeError = Exception('저장 실패');
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('실행 취소'), findsNothing);
  });
}
