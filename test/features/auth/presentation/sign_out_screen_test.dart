import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/auth/domain/auth_status.dart';

import '../../../support/fake_auth_repository.dart';
import '../../../support/fake_list_directory.dart';
import '../../../support/fake_shopping_repository.dart';
import '../../../support/fake_sync_engine.dart';
import '../../../support/pump_app.dart';

Finder _key(String value) => find.byKey(Key(value));
final Finder _signOut = _key('account.signOut');
final Finder _dialog = find.byType(AlertDialog);

void main() {
  late FakeAuthRepository auth;
  late FakeSyncEngine engine;

  setUp(() {
    auth = FakeAuthRepository(
      status: FakeAuthRepository.signedIn,
      serverName: '엄마',
    );
    engine = FakeSyncEngine();
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...shoppingOverrides(FakeShoppingRepository(), engine: engine),
          authRepositoryProvider.overrideWith((ref) async => auth),
        ],
        child: const NestApp(),
      ),
    );
    await settle(tester);
    await openRoute(tester, AppRoutes.account);
  }

  testWidgets('보낼 것이 없으면 묻지 않고 로그아웃한다', (tester) async {
    auth.gate = null;
    await open(tester);
    final gate = auth.gate = Completer();
    await tester.tap(_signOut);
    await tester.pump();
    expect(find.text('로그아웃하는 중이에요…'), findsOneWidget);
    await tester.tap(_signOut);
    gate.complete();
    await settle(tester);
    expect(_dialog, findsNothing);
    expect(_key('auth.email'), findsOneWidget);
    expect(auth.calls.where((call) => call == 'signOut'), hasLength(1));
  });

  testWidgets('남은 변경이 있으면 묻고, 취소하면 그대로 둔다', (tester) async {
    auth.unsent = 3;
    await open(tester);
    await tester.tap(_signOut);
    await settle(tester);
    expect(find.text('보내지 못한 변경 3개가 사라져요'), findsOneWidget);
    await tester.tap(_key('account.signOut.cancel'));
    await settle(tester);
    expect(auth.status, isA<SignedIn>());
    expect(auth.calls, isNot(contains('signOut discard')));

    await tester.tap(_signOut);
    await settle(tester);
    await tester.tap(_key('account.signOut.discard'));
    await settle(tester);
    expect(auth.calls.last, 'signOut discard');
    expect(_key('auth.email'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('이름을 불러오지 못한 화면에서도 묻는다', (tester) async {
    auth
      ..unsent = 1
      ..failure = AuthFailure.offline;
    await open(tester);
    await tester.tap(_signOut);
    await settle(tester);
    expect(find.text('보내지 못한 변경 1개가 사라져요'), findsOneWidget);
  });

  testWidgets('계정 삭제 창이 보내지 못한 변경을 알린다', (tester) async {
    engine.state = FakeSyncEngine.synced.copyWith(pendingRecords: 2);
    await open(tester);
    await tester.tap(_key('account.delete'));
    await settle(tester);
    expect(find.text('보내지 못한 변경 2개도 사라져요.'), findsOneWidget);
  });

  testWidgets('보관 중인 변경이 있으면 로그인 전에 알린다', (tester) async {
    auth.expireSession();
    engine.state = FakeSyncEngine.synced.copyWith(pendingRecords: 3);
    await open(tester);
    expect(_key('auth.keptChanges'), findsNothing);
    engine.state = engine.state.copyWith(isSuspended: true);
    await settle(tester);
    expect(
      find.text('다른 계정으로 로그인하면 이전 계정이 보내지 못한 변경 3개가 지워져요.'),
      findsOneWidget,
    );
  });
}
