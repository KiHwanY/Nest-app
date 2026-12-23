import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/backend/sync_connection.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_engine.dart';

import '../../support/fake_backend.dart';

void main() {
  test('로그인하면 연결하고, 계정이 바뀌면 다시 연결하고, 로그아웃하면 보관한다', () async {
    final server = FakeBackend();
    final engine = _RecordingEngine();
    final connection = SyncConnection(
      server.client,
      engine,
      Uri.parse('http://sync.test'),
    );
    addTearDown(() async {
      await connection.dispose();
      await server.client.dispose();
    });
    await pumpEventQueue();
    // 세션 없이 켜졌다. 지난번에 끝내지 못한 정리가 있으면 여기서 한다.
    expect(engine.calls, ['end discard=false']);

    engine.calls.clear();
    await server.signInAs('a');
    await server.signInAs('a');
    expect(engine.calls, ['connect a http://sync.test']);

    engine.calls.clear();
    await server.signInAs('b');
    await server.client.auth.signOut();
    await pumpEventQueue();
    expect(engine.calls, ['connect b http://sync.test', 'end discard=false']);
  });
}

final class _RecordingEngine implements SyncEngine {
  final calls = <String>[];

  @override
  Future<void> connect(SyncBackend backend) async =>
      calls.add('connect ${backend.userId} ${backend.endpoint}');

  @override
  Future<bool> endSession({required bool discardPending}) async {
    calls.add('end discard=$discardPending');
    return true;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
