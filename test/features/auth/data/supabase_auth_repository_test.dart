import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/auth/domain/email_address.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../support/fake_clock.dart';
import '../../../support/fake_session.dart';
import '../../../support/test_database.dart';

typedef _Handler = FutureOr<http.Response> Function(http.Request request);

void main() {
  late AppDatabase database;
  late SupabaseClient client;
  late SupabaseAuthRepository repository;
  late _Handler handler;

  http.Response reply(Object? body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  /// 프로필 조회에는 [name] 을, 나머지에는 성공을 돌려준다.
  _Handler serving(String name) =>
      (request) => request.url.path.endsWith('/profiles')
      ? reply([
          {'display_name': name, 'deleted_at': null},
        ])
      : reply(null);

  setUp(() async {
    database = await openTestDatabase(createTemporaryDatabasePath());
    handler = serving('엄마');
    client = SupabaseClient(
      'http://backend.test',
      'sb_publishable_test',
      httpClient: MockClient((request) async {
        final response = await handler(request);
        return http.Response.bytes(
          response.bodyBytes,
          response.statusCode,
          headers: response.headers,
          request: request,
        );
      }),
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    repository = SupabaseAuthRepository(
      client,
      database,
      // 응답을 붙잡아 두는 시험이 부하가 걸려도 끝날 만큼은 길어야 한다.
      timeout: const Duration(seconds: 2),
    );
    addTearDown(() async {
      await repository.dispose();
      await client.dispose();
      await database.close();
    });
  });

  Future<void> signInAs(String userId) async {
    await client.auth.setInitialSession(fakeSession(userId));
    await pumpEventQueue();
  }

  Future<String?> name() => repository.watchDisplayName().first;

  Future<int> cachedRows() async =>
      (await database.select(database.cachedProfiles).get()).length;

  Matcher failsWith(AuthFailure failure) => throwsA(
    isA<AuthFailureException>().having((e) => e.failure, 'failure', failure),
  );

  test('구독하면 현재 상태를 바로 알려 준다', () async {
    expect(await repository.watchStatus().first, const AuthStatus.signedOut());

    await signInAs('a');

    const signedIn = AuthStatus.signedIn(userId: 'a', email: 'a@example.test');
    expect(await repository.watchStatus().first, signedIn);
    expect(await repository.watchStatus().first, signedIn);
  });

  test('이름은 서버에서 받아 로컬에서 읽는다', () async {
    await signInAs('a');
    expect(await name(), isNull);

    await repository.refreshProfile();
    expect(await name(), '엄마');

    await repository.saveDisplayName(DisplayName.tryParse('아빠')!);
    expect(await name(), '아빠');
  });

  test('로그아웃하면 서버 사본만 지우고 장보기 목록은 남긴다', () async {
    final shopping = DriftShoppingRepository(
      database,
      UuidV7IdGenerator(),
      FakeClock(),
    );
    await shopping.add(ShoppingItemInput.parse(name: '우유'));
    await signInAs('a');
    await repository.refreshProfile();

    handler = (_) => throw const SocketException('오프라인');
    await repository.signOut();

    expect(await repository.watchStatus().first, const AuthStatus.signedOut());
    expect(await cachedRows(), 0);
    expect((await shopping.watchItems().first).single.name, '우유');

    handler = serving('이웃');
    await signInAs('c');
    expect(await name(), isNull);
  });

  test('로그아웃한 뒤 도착한 응답은 버린다', () async {
    await signInAs('a');
    final response = Completer<http.Response>();
    handler = (request) =>
        request.url.path.endsWith('/profiles') ? response.future : reply(null);
    final refresh = repository.refreshProfile();
    await pumpEventQueue();

    await repository.signOut();
    await signInAs('c');
    response.complete(await serving('엄마')(_profilesRequest));
    await refresh;

    expect(await cachedRows(), 0);
  });

  test('서버가 세션을 거부하면 만료로 알리고 사본을 지운다', () async {
    await signInAs('a');
    await repository.refreshProfile();
    handler = (_) => reply({
      'code': 400,
      'error_code': 'refresh_token_not_found',
      'msg': 'Invalid Refresh Token',
    }, 400);

    await expectLater(client.auth.refreshSession(), throwsA(anything));
    await pumpEventQueue();

    expect(
      await repository.watchStatus().first,
      const AuthStatus.signedOut(expired: true),
    );
    await _eventually(() async => await cachedRows() == 0);
  });

  test('오프라인에서 토큰 갱신이 실패해도 로그인과 이름이 남는다', () async {
    await signInAs('a');
    await repository.refreshProfile();
    handler = (_) => throw const SocketException('오프라인');

    await expectLater(client.auth.refreshSession(), throwsA(anything));
    await pumpEventQueue();

    expect(await repository.watchStatus().first, isA<SignedIn>());
    expect(await name(), '엄마');
  });

  test('오프라인이면 이름 조회를 반복하지 않고 바로 알린다', () async {
    await signInAs('a');
    var requests = 0;
    handler = (_) {
      requests++;
      throw const SocketException('오프라인');
    };

    await expectLater(
      repository.refreshProfile(),
      failsWith(AuthFailure.offline),
    );
    expect(requests, 1);
  });

  test('다른 기기에서 지운 계정이면 로그아웃한다', () async {
    await signInAs('a');
    handler = (request) => request.url.path.endsWith('/profiles')
        ? reply([
            {'display_name': '탈퇴한 구성원', 'deleted_at': '2026-12-22'},
          ])
        : reply(null);

    await repository.refreshProfile();

    expect(await repository.watchStatus().first, isA<SignedOut>());
    expect(await cachedRows(), 0);
  });

  group('계정 삭제', () {
    http.Response gone() =>
        reply({'code': 'P0001', 'message': 'not_authenticated'}, 400);

    test('성공하면 로그아웃한다', () async {
      await signInAs('a');
      await repository.deleteAccount();
      expect(await repository.watchStatus().first, isA<SignedOut>());
    });

    test('이미 지워진 계정이면 성공으로 본다', () async {
      await signInAs('a');
      handler = (_) => gone();
      await repository.deleteAccount();
      expect(await repository.watchStatus().first, isA<SignedOut>());
    });

    test('서버에 닿지 못하면 로그인을 유지한다', () async {
      await signInAs('a');
      handler = (_) => throw const SocketException('오프라인');
      await expectLater(
        repository.deleteAccount(),
        failsWith(AuthFailure.offline),
      );
      expect(await repository.watchStatus().first, isA<SignedIn>());
    });
  });

  test('오류를 종류로 구분한다', () async {
    final email = EmailAddress.tryParse('a@example.test')!;
    http.Response error(int status, String code) =>
        reply({'code': status, 'error_code': code, 'msg': 'x'}, status);

    handler = (_) => error(429, 'over_email_send_rate_limit');
    await expectLater(
      repository.sendCode(email),
      failsWith(AuthFailure.rateLimited),
    );
    handler = (_) => error(403, 'otp_expired');
    await expectLater(
      repository.verifyCode(email, '000000'),
      failsWith(AuthFailure.invalidCode),
    );
    handler = (_) => error(500, 'unexpected_failure');
    await expectLater(
      repository.sendCode(email),
      failsWith(AuthFailure.unknown),
    );
    handler = (_) => Completer<http.Response>().future;
    await expectLater(
      repository.sendCode(email),
      failsWith(AuthFailure.offline),
    );
    handler = (_) => throw http.ClientException('끊김');
    await expectLater(
      repository.sendCode(email),
      failsWith(AuthFailure.offline),
    );
  });
}

final _profilesRequest = http.Request(
  'GET',
  Uri.parse('http://backend.test/rest/v1/profiles'),
);

Future<void> _eventually(Future<bool> Function() condition) async {
  for (var i = 0; i < 50; i++) {
    if (await condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('조건을 만족하지 않았다');
}
