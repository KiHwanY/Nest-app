// 1단계 QA 보강: 저장이 느릴 때의 추가, 연속 삭제, 실패 경로.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/domain/shopping_repository.dart';

import '../../../support/fake_list_directory.dart';
import '../../../support/fake_shopping_repository.dart';

/// 추가를 [gate] 가 끝날 때까지 붙잡는다.
final class _Gated implements ShoppingRepository {
  new(this.inner);

  final FakeShoppingRepository inner;
  Completer<void>? gate;
  int addStarted = 0;

  @override
  Future<String> add(ShoppingItemInput input) async {
    addStarted++;
    await gate?.future;
    return await inner.add(input);
  }

  @override
  Stream<List<ShoppingItem>> watchItems() => inner.watchItems();
  @override
  Future<void> edit(
    String id,
    ShoppingItemInput input, {
    ShoppingItem? base,
    AssigneeChange? assignee,
  }) => inner.edit(id, input, base: base, assignee: assignee);
  @override
  Future<void> setChecked(String id, {required bool checked}) =>
      inner.setChecked(id, checked: checked);
  @override
  Future<void> softDelete(Set<String> ids) => inner.softDelete(ids);
  @override
  Future<void> restore(Set<String> ids) => inner.restore(ids);
}

ShoppingItem _item(String id, String name) =>
    ShoppingItem(id: id, name: name, updatedAt: DateTime.utc(2026, 12, 22));

final Finder _name = find.byKey(const Key('shopping.input.name'));
final Finder _quantity = find.byKey(const Key('shopping.input.quantity'));
final Finder _add = find.byKey(const Key('shopping.input.add'));

String _text(WidgetTester tester, Finder finder) =>
    tester.widget<TextField>(finder).controller!.text;

void main() {
  Future<void> pumpApp(WidgetTester tester, ShoppingRepository repository) =>
      tester.pumpWidget(
        ProviderScope(
          overrides: [...shoppingOverrides(repository)],
          child: const NestApp(),
        ),
      );

  testWidgets('저장 중 연속 탭은 1번만 저장하고, 새로 친 글자는 남긴다', (tester) async {
    final repository = _Gated(FakeShoppingRepository())..gate = Completer();
    await pumpApp(tester, repository);
    await tester.pumpAndSettle();

    await tester.enterText(_name, '우유');
    await tester.tap(_add);
    await tester.tap(_add);
    await tester.pump();
    await tester.enterText(_name, '계란');
    repository.gate!.complete();
    await tester.pumpAndSettle();

    expect(repository.addStarted, 1);
    expect(_text(tester, _name), '계란');
    expect(find.widgetWithText(ListTile, '우유'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('수량 칸에서 완료해도 저장 실패 시 두 칸이 남는다', (tester) async {
    await pumpApp(
      tester,
      FakeShoppingRepository()..writeError = Exception('x'),
    );
    await tester.pumpAndSettle();

    await tester.enterText(_name, '우유');
    await tester.enterText(_quantity, '2개');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('저장하지 못했어요'), findsOneWidget);
    expect(_text(tester, _name), '우유');
    expect(_text(tester, _quantity), '2개');
  });

  testWidgets('연속 삭제는 알림을 대체하고 실행 취소는 마지막 것만 되돌린다', (tester) async {
    await pumpApp(
      tester,
      FakeShoppingRepository(items: [_item('1', '우유'), _item('2', '계란')]),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.text('우유'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.text('계란'), const Offset(-600, 0));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('계란 삭제됨'), findsOneWidget);
    await tester.tap(find.text('실행 취소'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, '계란'), findsOneWidget);
    expect(find.widgetWithText(ListTile, '우유'), findsNothing);
  });
}
