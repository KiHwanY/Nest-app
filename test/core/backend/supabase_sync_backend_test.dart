import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nest/core/backend/supabase_sync_backend.dart';
import 'package:nest/sync/sync_backend.dart';

import '../../support/fake_backend.dart';
import '../../support/fake_session.dart';

void main() {
  late FakeBackend server;
  late SupabaseSyncBackend backend;
  setUp(() async {
    server = FakeBackend();
    await server.signInAs('a');
    backend = SupabaseSyncBackend(
      server.client,
      endpoint: Uri.parse('http://sync.test'),
      userId: 'a',
      timeout: const Duration(milliseconds: 200),
    );
  });
  tearDown(() => server.client.dispose());

  const mutation = SyncMutation(
    id: '1',
    kind: MutationKind.patch,
    data: {'name': '우유'},
    previous: {'checked_at': null},
  );
  Future<UploadFailure> failureOf(Handler handler) async {
    server.handlers['save'] = handler;
    try {
      await backend.upload('save', [mutation]);
    } on UploadException catch (error) {
      return error.failure;
    }
    fail('실패해야 한다');
  }

  test('계정과 변경을 보내고 항목별 결과를 돌려준다', () async {
    server.handlers['save'] = (_) => jsonReply([
      {'id': '1', 'status': 'applied'},
      {'id': '1', 'status': 'ignored'},
      {'id': '1', 'status': 'rejected', 'reason': 'not_allowed'},
    ]);
    final results = await backend.upload('save', [mutation]);

    expect(results.map((r) => (r.status, r.reason)), [
      (MutationStatus.applied, null),
      (MutationStatus.ignored, null),
      (MutationStatus.rejected, 'not_allowed'),
    ]);
    expect(server.requests.single.body, {
      'user_id': 'a',
      'changes': [
        {
          'op': 'patch',
          'id': '1',
          'data': {'name': '우유'},
          'previous': {'checked_at': null},
        },
      ],
    });
  });

  test('오류를 버릴 것과 다시 보낼 것으로 나눈다', () async {
    http.Response error(String code, int status) =>
        jsonReply({'code': code, 'message': 'x'}, status);
    final cases = <Handler, UploadFailure>{
      (_) => throw const SocketException('x'): UploadFailure.retry,
      (_) => Completer<http.Response>().future: UploadFailure.retry,
      (_) => http.Response('bad gateway', 502): UploadFailure.retry,
      (_) => http.Response('slow down', 429): UploadFailure.retry,
      (_) => error('40P01', 500): UploadFailure.retry,
      (_) => error('57014', 500): UploadFailure.retry,
      (_) => error('PGRST002', 503): UploadFailure.retry,
      (_) => error('PGRST303', 401): UploadFailure.unauthorized,
      (_) => error('22P05', 400): UploadFailure.badData,
      (_) => error('23514', 400): UploadFailure.badData,
      // 함수가 없거나 권한이 빠진 배포 문제다. 사용자의 변경을 버리면 안 된다.
      (_) => error('PGRST202', 404): UploadFailure.serverProblem,
      (_) => error('42501', 403): UploadFailure.serverProblem,
      (_) => rejected('wrong_user'): UploadFailure.serverProblem,
      (_) => jsonReply('이상한 응답'): UploadFailure.serverProblem,
    };
    for (final (index, MapEntry(key: handler, value: failure))
        in cases.entries.indexed) {
      expect(await failureOf(handler), failure, reason: '$index번째');
    }
    expect(server.client.auth.currentUser?.id, 'a');
  });

  test('서버에서 지워진 계정이면 로그아웃한다', () async {
    expect(
      await failureOf((_) => rejected('not_authenticated')),
      UploadFailure.accountGone,
    );
    expect(server.client.auth.currentUser, isNull);
  });

  test('계정이 바뀌면 이전 계정의 연결로는 아무것도 보내지 않는다', () async {
    await server.signInAs('b');
    await expectLater(
      backend.upload('save', [mutation]),
      throwsA(isA<UploadException>()),
    );
    await expectLater(
      backend.accessToken(refresh: false),
      throwsA(isA<UploadException>()),
    );
    expect(server.requests, isEmpty);
  });

  test('평소에는 현재 토큰을 주고, 거부되면 한 번 갱신한다', () async {
    final current = server.client.auth.currentSession!.accessToken;
    expect(await backend.accessToken(refresh: false), current);
    expect(server.names, isEmpty);

    // 갱신에 실패해도 로그아웃하지 않는다.
    server.handlers['token'] = (_) => throw const SocketException('x');
    await expectLater(backend.accessToken(refresh: true), throwsA(anything));
    expect(server.names, contains('token'));
    expect(server.client.auth.currentUser?.id, 'a');
  });

  test('기기 시계가 앞서 새 토큰이 만료로 보여도 거듭 갱신하지 않는다', () async {
    server.handlers['token'] = (_) => jsonReply(
      jsonDecode(fakeSession('a', validFor: const Duration(seconds: -60))),
    );
    for (var i = 0; i < 3; i++) {
      await backend.accessToken(refresh: i == 0);
    }
    expect(server.names, ['token']);
  });

  test('새 토큰도 계속 거부되면 1분 안에 다시 갱신하지 않는다', () async {
    server.handlers['token'] = (_) => jsonReply(jsonDecode(fakeSession('a')));
    for (var i = 0; i < 3; i++) {
      await backend.accessToken(refresh: true);
    }
    expect(server.names, ['token']);
  });
}
