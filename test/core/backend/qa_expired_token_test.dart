import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/backend/supabase_sync_backend.dart';

import '../../support/fake_backend.dart';
import '../../support/fake_session.dart';

/// 3a QA(AC16): 처음부터 만료된 토큰을 가진 채 연결하는 경우.
void main() {
  test('만료된 세션이면 갱신을 한 번만 하고 새 토큰을 준다', () async {
    final server = FakeBackend();
    addTearDown(server.client.dispose);
    final expired = fakeSession('a', validFor: const Duration(minutes: -1));
    await server.client.auth.setInitialSession(expired);
    final fresh = jsonDecode(fakeSession('a')) as Map<String, Object?>;
    server.handlers['token'] = (_) => jsonReply(fresh);
    final backend = SupabaseSyncBackend(
      server.client,
      endpoint: Uri.parse('http://sync.test'),
      userId: 'a',
    );

    for (var i = 0; i < 2; i++) {
      expect(await backend.accessToken(refresh: false), fresh['access_token']);
    }
    expect(server.names, ['token']);
  });
}
