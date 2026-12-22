import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';

import '../../../support/fake_auth_repository.dart';
import '../../../support/fake_group_repository.dart';
import '../../../support/fake_shopping_repository.dart';
import '../../../support/pump_app.dart';

/// QA 추가 검사(2단계 AC22 의 2a 범위).
void main() {
  Finder key(String value) => find.byKey(Key(value));

  Future<void> open(
    WidgetTester tester,
    FakeAuthRepository auth, {
    FakeShoppingRepository? shopping,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shoppingRepositoryProvider.overrideWith(
            (ref) async => shopping ?? FakeShoppingRepository(),
          ),
          authRepositoryProvider.overrideWith((ref) async => auth),
          groupRepositoryProvider.overrideWith(
            (ref) async => FakeGroupRepository(),
          ),
        ],
        child: const NestApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  FakeAuthRepository signedIn() =>
      FakeAuthRepository(status: FakeAuthRepository.signedIn, serverName: '엄마');

  for (final failure in [AuthFailure.offline, AuthFailure.unknown]) {
    testWidgets('이름 저장 실패는 입력을 남기고 1번만 보낸다: ${failure.name}', (tester) async {
      final auth = signedIn();
      await open(tester, auth);
      await openRoute(tester, AppRoutes.account);
      await tester.tap(key('account.name'));
      await settle(tester);

      auth
        ..calls.clear()
        ..failure = failure
        ..gate = Completer<void>();
      await tester.enterText(key('auth.displayName'), '아빠');
      await tester.tap(key('auth.submit'));
      await tester.pump();
      await tester.tap(key('auth.submit'), warnIfMissed: false);
      auth.gate!.complete();
      await settle(tester);

      expect(auth.calls, ['saveDisplayName']);
      expect(find.textContaining('다시 시도해 주세요'), findsOneWidget);
      expect(find.widgetWithText(TextField, '아빠'), findsOneWidget);
    });
  }

  testWidgets('계정 삭제를 두 번 눌러도 1번만 보낸다', (tester) async {
    final auth = signedIn();
    await open(tester, auth);
    await openRoute(tester, AppRoutes.account);
    await tester.tap(key('account.delete'));
    await settle(tester);
    await tester.enterText(key('account.delete.confirm'), '삭제');
    await tester.pump();

    auth
      ..calls.clear()
      ..failure = AuthFailure.offline
      ..gate = Completer<void>();
    await tester.tap(key('account.delete.submit'));
    await tester.pump();
    await tester.tap(key('account.delete.submit'), warnIfMissed: false);
    auth.gate!.complete();
    await settle(tester);

    expect(auth.calls, ['deleteAccount']);
    expect(find.text('인터넷에 연결한 뒤 다시 시도해 주세요'), findsOneWidget);
    expect(find.widgetWithText(TextField, '삭제'), findsOneWidget);
  });

  testWidgets('로그인 실패가 장보기의 실행 취소를 지우지 않는다', (tester) async {
    final shopping = FakeShoppingRepository();
    await shopping.add(ShoppingItemInput.parse(name: '우유'));
    final auth = FakeAuthRepository()..failure = AuthFailure.offline;
    await open(tester, auth, shopping: shopping);

    await tester.drag(
      find.widgetWithText(ShoppingItemTile, '우유'),
      const Offset(-600, 0),
    );
    await settle(tester);
    expect(find.text('실행 취소'), findsOneWidget);

    await openRoute(tester, AppRoutes.account);
    await tester.enterText(key('auth.email'), 'mom@example.test');
    await tester.tap(key('auth.submit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('다시 시도해 주세요'), findsOneWidget);
    expect(find.text('실행 취소'), findsOneWidget);
  });
}
