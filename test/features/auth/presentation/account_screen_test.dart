import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/core/backend/backend_client.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/auth/data/unavailable_auth_repository.dart';
import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';

import '../../../support/fake_auth_repository.dart';
import '../../../support/fake_group_repository.dart';
import '../../../support/fake_shopping_repository.dart';
import '../../../support/pump_app.dart';

final Finder _email = find.byKey(const Key('auth.email'));
final Finder _code = find.byKey(const Key('auth.code'));
final Finder _name = find.byKey(const Key('auth.displayName'));
final Finder _submit = find.byKey(const Key('auth.submit'));
final Finder _resend = find.byKey(const Key('auth.resend'));

void main() {
  Future<void> openAccount(
    WidgetTester tester,
    FutureOr<AuthRepository> Function() repository,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shoppingRepositoryProvider.overrideWith(
            (ref) async => FakeShoppingRepository(),
          ),
          authRepositoryProvider.overrideWith((ref) async {
            return await repository();
          }),
          groupRepositoryProvider.overrideWith(
            (ref) async => FakeGroupRepository(),
          ),
        ],
        child: const NestApp(),
      ),
    );
    await tester.pumpAndSettle();
    await openRoute(tester, AppRoutes.account);
  }

  Future<void> submit(WidgetTester tester, Finder field, String text) async {
    await tester.enterText(field, text);
    await tester.tap(_submit);
    await settle(tester);
  }

  testWidgets('이메일 → 코드 → 이름 → 계정 정보', (tester) async {
    await openAccount(tester, FakeAuthRepository.new);

    await submit(tester, _email, ' Mom@Example.test ');
    expect(find.textContaining('mom@example.test'), findsOneWidget);

    await submit(tester, _code, '000000');
    expect(find.text('코드가 틀렸거나 만료됐어요'), findsOneWidget);
    expect(find.text('000000'), findsOneWidget);

    await submit(tester, _code, FakeAuthRepository.code);
    await submit(tester, _name, ' 엄마 ');
    await tester.pumpAndSettle();

    expect(find.text('엄마'), findsOneWidget);
    expect(find.text('mom@example.test'), findsOneWidget);
  });

  testWidgets('이미 이름이 있으면 이름을 묻지 않는다', (tester) async {
    await openAccount(
      tester,
      () => FakeAuthRepository(
        status: FakeAuthRepository.signedIn,
        serverName: '엄마',
      ),
    );

    expect(_name, findsNothing);
    expect(find.text('엄마'), findsOneWidget);
  });

  testWidgets('이름을 불러오지 못하면 새로 입력받지 않는다', (tester) async {
    final repository = FakeAuthRepository(
      status: FakeAuthRepository.signedIn,
      serverName: '엄마',
    )..failure = AuthFailure.offline;
    await openAccount(tester, () => repository);
    expect(_name, findsNothing);
    expect(find.text('이름을 불러오지 못했어요'), findsOneWidget);

    repository.failure = null;
    await tester.tap(find.byKey(const Key('auth.retry')));
    await tester.pumpAndSettle();
    expect(find.text('엄마'), findsOneWidget);
  });

  testWidgets('잘못된 입력은 서버에 보내지 않는다', (tester) async {
    final repository = FakeAuthRepository();
    await openAccount(tester, () => repository);

    await submit(tester, _email, 'mom');
    expect(find.text('이메일 주소를 확인해 주세요'), findsOneWidget);
    expect(repository.calls, isEmpty);

    await submit(tester, _email, 'mom@example.test');
    await submit(tester, _code, '123');
    expect(find.text('코드 6자리를 입력해 주세요'), findsOneWidget);
    expect(repository.calls, ['sendCode']);
  });

  for (final failure in [AuthFailure.offline, AuthFailure.unknown]) {
    testWidgets('실패하면 입력을 남기고 이유를 알린다: ${failure.name}', (tester) async {
      final repository = FakeAuthRepository()..failure = failure;
      await openAccount(tester, () => repository);

      await submit(tester, _email, 'mom@example.test');

      expect(find.textContaining('다시 시도해 주세요'), findsOneWidget);
      expect(find.text('mom@example.test'), findsOneWidget);
    });
  }

  testWidgets('처리 중에 두 번 눌러도 한 번만 보낸다', (tester) async {
    final repository = FakeAuthRepository()..gate = Completer<void>();
    await openAccount(tester, () => repository);

    await submit(tester, _email, 'mom@example.test');
    await tester.tap(_submit, warnIfMissed: false);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(repository.calls, ['sendCode']);

    repository.gate!.complete();
    await settle(tester);
    expect(_code, findsOneWidget);
  });

  testWidgets('방금 보낸 코드가 있으면 다시 받지 않고 입력할 수 있다', (tester) async {
    final repository = FakeAuthRepository()..failure = AuthFailure.rateLimited;
    await openAccount(tester, () => repository);
    await submit(tester, _email, 'mom@example.test');
    expect(find.textContaining('이미 받은 코드'), findsOneWidget);

    await tester.tap(find.byKey(const Key('auth.haveCode')));
    await tester.pump();
    expect(_code, findsOneWidget);
  });

  testWidgets('60초 뒤에 코드를 다시 받을 수 있다', (tester) async {
    final repository = FakeAuthRepository();
    await openAccount(tester, () => repository);
    await submit(tester, _email, 'mom@example.test');

    expect(tester.widget<TextButton>(_resend).onPressed, isNull);
    for (var i = 0; i < 61; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.tap(_resend);
    await tester.pump();
    await tester.pump();

    expect(repository.calls, ['sendCode', 'sendCode']);
    expect(find.text('코드를 다시 보냈어요'), findsOneWidget);
    expect(tester.widget<TextButton>(_resend).onPressed, isNull);
  });

  testWidgets('서버가 세션을 거부하면 다시 로그인을 안내한다', (tester) async {
    final repository = FakeAuthRepository(
      status: FakeAuthRepository.signedIn,
      serverName: '엄마',
    );
    await openAccount(tester, () => repository);

    repository.expireSession();
    await tester.pumpAndSettle();

    expect(find.textContaining('다시 로그인해 주세요'), findsOneWidget);
    expect(find.text('엄마'), findsNothing);
  });

  testWidgets('이름을 바꾸고 로그아웃한다', (tester) async {
    final repository = FakeAuthRepository(
      status: FakeAuthRepository.signedIn,
      serverName: '엄마',
    );
    await openAccount(tester, () => repository);

    await tester.tap(find.byKey(const Key('account.name')));
    await tester.pumpAndSettle();
    await submit(tester, _name, '아빠');
    await tester.pumpAndSettle();
    expect(find.text('아빠'), findsOneWidget);
    expect(_name, findsNothing);

    await tester.tap(find.byKey(const Key('account.signOut')));
    await tester.pumpAndSettle();
    expect(_email, findsOneWidget);
  });

  testWidgets('"삭제" 를 입력해야 계정을 지우고, 실패하면 이유를 보인다', (tester) async {
    final repository = FakeAuthRepository(
      status: FakeAuthRepository.signedIn,
      serverName: '엄마',
    );
    await openAccount(tester, () => repository);
    final submitDelete = find.byKey(const Key('account.delete.submit'));

    await tester.tap(find.byKey(const Key('account.delete')));
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(submitDelete).onPressed, isNull);

    repository.failure = AuthFailure.offline;
    await tester.enterText(
      find.byKey(const Key('account.delete.confirm')),
      '삭제',
    );
    await tester.pump();
    await tester.tap(submitDelete);
    await tester.pumpAndSettle();
    expect(find.text('인터넷에 연결한 뒤 다시 시도해 주세요'), findsOneWidget);

    repository.failure = null;
    await tester.tap(submitDelete);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(_email, findsOneWidget);
  });

  group('인증이 고장 나도 장보기는 쓸 수 있다', () {
    final cases = <String, FutureOr<AuthRepository> Function()>{
      '서버 설정 없음': () => const UnavailableAuthRepository(),
      '보안 저장소 오류': () => throw Exception('키체인 오류'),
      '응답 없음': () => Completer<AuthRepository>().future,
    };
    for (final MapEntry(key: name, value: repository) in cases.entries) {
      testWidgets(name, (tester) async {
        await openAccount(tester, repository);
        expect(find.byKey(const Key('account.screen')), findsOneWidget);
        expect(_email, findsNothing);

        await tester.pageBack();
        await settle(tester);
        await tester.pageBack();
        await settle(tester);
        await tester.enterText(
          find.byKey(const Key('shopping.input.name')),
          '우유',
        );
        await tester.tap(find.byKey(const Key('shopping.input.add')));
        await settle(tester);

        expect(find.widgetWithText(ShoppingItemTile, '우유'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('서버 설정이 없으면 그렇다고 알린다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shoppingRepositoryProvider.overrideWith(
            (ref) async => FakeShoppingRepository(),
          ),
          backendConfigProvider.overrideWithValue(null),
        ],
        child: const NestApp(),
      ),
    );
    await tester.pumpAndSettle();
    await openRoute(tester, AppRoutes.account);

    expect(find.text('이 빌드에는 서버 설정이 없어요'), findsOneWidget);
  });

  testWidgets('큰 글자에서도 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(640, 1136);
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openAccount(tester, FakeAuthRepository.new);
    await submit(tester, _email, 'mom@example.test');

    expect(_code, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
