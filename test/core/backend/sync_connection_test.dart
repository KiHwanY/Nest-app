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

  test('연결에 실패하면 간격을 두고 다시 시도하고, 끝내면 멈춘다', () async {
    final server = FakeBackend();
    await server.signInAs('a');
    final engine = _RecordingEngine()..failures = 2;
    final connection = SyncConnection(
      server.client,
      engine,
      Uri.parse('http://sync.test'),
      retryDelay: const Duration(milliseconds: 20),
    );
    addTearDown(server.client.dispose);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(engine.calls, List.filled(3, 'connect a http://sync.test'));

    engine
      ..calls.clear()
      ..failures = 100;
    await server.signInAs('b');
    await connection.dispose();
    final count = engine.calls.length;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(engine.calls, hasLength(count));
  });
}

final class _RecordingEngine implements SyncEngine {
  final calls = <String>[];
  int failures = 0;

  @override
  Future<void> connect(SyncBackend backend) async {
    calls.add('connect ${backend.userId} ${backend.endpoint}');
    if (failures > 0) {
      failures--;
      throw StateError('x');
    }
  }

  @override
  Future<bool> endSession({
    required bool discardPending,
    bool forgetRejections = false,
  }) async {
    calls.add('end discard=$discardPending');
    return true;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
