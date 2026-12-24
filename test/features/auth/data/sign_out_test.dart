import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/shopping/data/drift_list_directory.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/sync/sync_engine.dart';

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
    expect(engine.calls, ['flush', 'end abort']);
    expect(engine.state.pendingRecords, 3);
  });

  test('기다리는 사이에 다 보내면 로그아웃한다', () async {
    engine.onFlush = () => engine.state = FakeSyncEngine.synced;
    expect(await repository.signOut(), 0);
    expect(await isSignedIn(), isFalse);
  });

  test('보낼 것이 없으면 기다리지 않는다', () async {
    // 세션보다 먼저 비운다.
    engine
      ..state = FakeSyncEngine.synced
      ..onEnd = () => expect(backend.client.auth.currentUser, isNotNull);
    expect(await repository.signOut(), 0);
    expect(engine.calls, ['end abort']);
    expect(await isSignedIn(), isFalse);
  });

  test('버리기로 하면 기다리지 않고 비운다', () async {
    expect(await repository.signOut(discardPending: true), 0);
    expect(engine.calls, ['end discard']);
    expect(await isSignedIn(), isFalse);
  });

  test('계정을 지우면 거부 기록까지 지운다', () async {
    backend.handlers['delete_account'] = (_) => jsonReply(null);
    await repository.deleteAccount();
    expect(engine.calls, ['end discard forget']);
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

  test('이름을 저장하다 계정이 없다고 하면 큐는 버리지 않고 세션만 지운다', () async {
    backend.handlers['save_profile'] = (_) => rejected('not_authenticated');
    await expectLater(
      repository.saveDisplayName(DisplayName.tryParse('엄마')!),
      throwsA(isA<AuthFailureException>()),
    );
    expect(engine.calls, isEmpty);
    expect(await isSignedIn(), isFalse);
  });

  test('세션이 끊겨도 데이터를 숨기기 전에는 다른 그룹으로 넘어가지 않는다', () async {
    final directory = DriftListDirectory(database);
    await arriveGroup(database, 'g1', '우리집', members: {'a': '엄마'});
    await arriveGroup(database, 'g2', '하우스', members: {'a': '엄마'});
    await directory.select(const GroupList('g2'));
    final seen = <ShoppingListRef>[];
    final subscription = directory.watch().listen((l) => seen.add(l.current));
    addTearDown(subscription.cancel);
    Future<void> wait() =>
        Future<void>.delayed(const Duration(milliseconds: 100));
    await wait();

    await backend.client.auth.signOut();
    await wait();
    expect(seen, [const GroupList('g2')]);

    await engine.endSession(unsent: UnsentPolicy.hide);
    await wait();
    expect(seen, [const GroupList('g2'), const DeviceList()]);
    expect(await database.select(database.currentLists).get(), isEmpty);
  });
}
