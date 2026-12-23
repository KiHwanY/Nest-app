import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/sync/sync_engine.dart';

import '../../../support/fake_backend.dart';
import '../../../support/fake_sync_engine.dart';

void main() {
  late FakeSyncEngine engine;
  late AppDatabase database;
  late FakeBackend backend;
  late SupabaseGroupRepository repository;

  setUp(() async {
    engine = FakeSyncEngine();
    database = await openDatabaseWith(engine);
    backend = FakeBackend();
    repository = SupabaseGroupRepository(
      backend.client,
      database,
      UuidV7IdGenerator(),
    );
    addTearDown(() async {
      await repository.dispose();
      await backend.client.dispose();
      await database.close();
    });
    await backend.signInAs('a');
  });

  test('도착한 그룹을 이름순으로, 소유자를 먼저 보인다', () async {
    await arriveGroup(
      database,
      'g3',
      '하우스',
      members: {'z': '지우', 'a': '엄마', 'b': '가영'},
    );
    await arriveGroup(database, 'g1', '우리집', members: {'a': '엄마', 'b': '가영'});
    // 내가 구성원이 아닌 그룹은 이전 계정이 남긴 것이다.
    await arriveGroup(database, 'g2', '이웃집', members: {'c': '이웃'});

    expect(await repository.watchGroups('a').first, [
      const Group(
        id: 'g1',
        name: '우리집',
        myRole: GroupRole.owner,
        members: [
          GroupMember(userId: 'a', displayName: '엄마', role: GroupRole.owner),
          GroupMember(userId: 'b', displayName: '가영', role: GroupRole.member),
        ],
      ),
      const Group(
        id: 'g3',
        name: '하우스',
        myRole: GroupRole.member,
        members: [
          GroupMember(userId: 'z', displayName: '지우', role: GroupRole.owner),
          GroupMember(userId: 'b', displayName: '가영', role: GroupRole.member),
          GroupMember(userId: 'a', displayName: '엄마', role: GroupRole.member),
        ],
      ),
    ]);
  });

  test('한 번 받은 뒤에는 오프라인이어도 ready 다', () async {
    const synced = FakeSyncEngine.synced;
    final first = synced.copyWith(hasSynced: false);
    final cases = {
      first.copyWith(phase: SyncPhase.connecting): GroupSync.receiving,
      first.copyWith(phase: SyncPhase.off, ownerId: null): GroupSync.receiving,
      first.copyWith(phase: SyncPhase.online): GroupSync.receiving,
      first.copyWith(phase: SyncPhase.offline): GroupSync.offline,
      first.copyWith(phase: SyncPhase.failed): GroupSync.failed,
      synced: GroupSync.ready,
      synced.copyWith(phase: SyncPhase.offline): GroupSync.ready,
      // 이전 계정의 데이터가 아직 남아 있다.
      synced.copyWith(ownerId: 'c'): GroupSync.receiving,
    };
    for (final MapEntry(key: state, value: expected) in cases.entries) {
      engine.state = state;
      expect(await repository.watchSync('a').first, expected, reason: '$state');
    }
  });

  test('변경이 도착할 때까지 기다리고, 시간을 넘기면 포기한다', () async {
    bool hasGroup(List<Group> groups) => groups.isNotEmpty;
    final arrival = repository.waitUntil(hasGroup);
    await pumpEventQueue();
    await arriveGroup(database, 'g1', '우리집', members: {'a': '엄마'});
    expect(await arrival.timeout(const Duration(seconds: 2)), isTrue);

    final watch = Stopwatch()..start();
    expect(
      await repository.waitUntil(
        (groups) => groups.length > 1,
        timeout: const Duration(milliseconds: 100),
      ),
      isFalse,
    );
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));

    await backend.client.auth.signOut();
    expect(await repository.waitUntil(hasGroup), isFalse);
  });
}
