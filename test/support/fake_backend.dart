import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fake_session.dart';

typedef Handler = FutureOr<http.Response> Function(http.Request request);

http.Response jsonReply(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// 서버 함수가 [reason] 으로 거부한 응답.
http.Response rejected(String reason) =>
    jsonReply({'code': 'P0001', 'message': reason}, 400);

/// 받은 요청을 기록하고 정해 둔 응답을 주는 서버.
final class FakeBackend {
  new() {
    client = SupabaseClient(
      'http://backend.test',
      'sb_publishable_test',
      httpClient: MockClient((request) async {
        final name = request.url.pathSegments.last;
        requests.add((
          name: name,
          body: request.body.isEmpty
              ? const {}
              // 인자가 없는 함수는 본문이 null 이다.
              : jsonDecode(request.body) as Map<String, Object?>? ?? const {},
        ));
        final handler = handlers[name];
        final response = handler == null
            ? jsonReply(null)
            : await handler(request);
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
  }

  late final SupabaseClient client;

  /// 경로의 마지막 부분(테이블이나 함수 이름)별 응답. 없으면 null 로 성공한다.
  final Map<String, Handler> handlers = {};
  final List<({String name, Map<String, Object?> body})> requests = [];

  List<String> get names => [for (final request in requests) request.name];

  Future<void> signInAs(String userId) async {
    await client.auth.setInitialSession(fakeSession(userId));
    await pumpEventQueue();
  }
}
