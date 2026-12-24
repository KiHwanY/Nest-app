import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/auth/domain/auth_status.dart';

import '../../../support/fake_backend.dart';
import '../../../support/fake_sync_engine.dart';

void main() {
  late FakeSyncEngine engine;
  late AppDatabase database;
  late FakeBackend backend;
  late SupabaseAuthRepository repository;

  setUp(() async {
    engine = FakeSyncEngine()
      ..state = FakeSyncEngine.synced.copyWith(pendingRecords: 3);
    database = await openDatabaseWith(engine);
    backend = FakeBackend();
    repository = SupabaseAuthRepository(backend.client, database);
    addTearDown(() async {
      await repository.dispose();
      await backend.client.dispose();
      await database.close();
    });
    await backend.signInAs('a');
  });

  Future<bool> isSignedIn() async =>
      await repository.watchStatus().first is SignedIn;

  test('남은 것이 있으면 세션과 큐를 그대로 두고 수를 알린다', () async {
    expect(await repository.signOut(), 3);
    expect(await isSignedIn(), isTrue);
    expect(engine.calls, ['flush']);
    expect(engine.state.pendingRecords, 3);
  });

  test('기다리는 사이에 다 보내면 로그아웃한다', () async {
    engine.onFlush = () => engine.state = FakeSyncEngine.synced;
    expect(await repository.signOut(), 0);
    expect(await isSignedIn(), isFalse);
  });

  test('보낼 것이 없으면 기다리지 않는다', () async {
    engine.state = FakeSyncEngine.synced;
    expect(await repository.signOut(), 0);
    expect(engine.calls, ['end discard=true forget=false']);
    expect(await isSignedIn(), isFalse);
  });

  test('버리기로 하면 기다리지 않고 비운다', () async {
    expect(await repository.signOut(discardPending: true), 0);
    expect(engine.calls, ['end discard=true forget=false']);
    expect(await isSignedIn(), isFalse);
  });

  test('계정을 지우면 거부 기록까지 지운다', () async {
    backend.handlers['delete_account'] = (_) => jsonReply(null);
    await repository.deleteAccount();
    expect(engine.calls, ['end discard=true forget=true']);
    expect(await isSignedIn(), isFalse);
  });

  test('계정 삭제에 실패하면 아무것도 지우지 않는다', () async {
    backend.handlers['delete_account'] = (_) =>
        jsonReply({'message': 'x'}, 500);
    await expectLater(
      repository.deleteAccount(),
      throwsA(isA<AuthFailureException>()),
    );
    expect(engine.calls, isEmpty);
    expect(await isSignedIn(), isTrue);
  });
}
