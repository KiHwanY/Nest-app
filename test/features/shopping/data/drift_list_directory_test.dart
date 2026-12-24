import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/features/shopping/data/drift_list_directory.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/sync/sync_engine.dart';

import '../../../support/fake_sync_engine.dart';

void main() {
  late FakeSyncEngine engine;
  late AppDatabase database;
  late DriftListDirectory directory;

  setUp(() async {
    engine = FakeSyncEngine();
    database = await openDatabaseWith(engine);
    addTearDown(database.close);
    directory = DriftListDirectory(database);
  });

  Future<ShoppingLists> current() => directory.watch().first;
  Future<void> arrive(String id, String name, [String user = 'a']) =>
      arriveGroup(database, id, name, members: {user: '엄마', 'b': '가영'});

  test('고른 적이 없으면 먼저 만들어진 그룹을 보이고 구성원은 이름순이다', () async {
    expect(await current(), const ShoppingLists(current: DeviceList()));

    await arrive('g2', '가가');
    await arrive('g1', '하하');
    await arrive('g0', '이웃집', 'c');

    final lists = await current();
    expect(lists.current, const GroupList('g1'));
    expect(lists.groups.map((group) => group.name), ['하하', '가가']);
    expect(lists.currentGroup!.members.map((m) => m.displayName), ['가영', '엄마']);
    expect(lists.isLost, isFalse);
  });

  test('고른 목록은 앱을 다시 켜도 남는다', () async {
    await arrive('g1', '우리집');
    await arrive('g2', '하우스');
    await directory.select(const GroupList('g2'));
    expect(
      (await DriftListDirectory(database).watch().first).current,
      const GroupList('g2'),
    );
    await directory.select(const DeviceList());
    expect(await current(), isA<ShoppingLists>());
    expect((await current()).current, const DeviceList());
    expect((await current()).isLost, isFalse);
  });

  test('자동으로 고른 그룹이 사라져도 다른 그룹으로 넘어가지 않는다', () async {
    await arrive('g1', '우리집');
    await arrive('g2', '하우스');
    final seen = <ShoppingLists>[];
    final subscription = directory.watch().listen(seen.add);
    addTearDown(subscription.cancel);
    Future<void> until(bool Function(ShoppingLists) test) async {
      for (var i = 0; i < 200 && (seen.isEmpty || !test(seen.last)); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(test(seen.last), isTrue, reason: '$seen');
    }

    await until((lists) => lists.current == const GroupList('g1'));
    await removeGroup(database, 'g1');
    await until((lists) => lists.isLost);
    expect(seen.last.current, const DeviceList());
    expect(
      seen.map((lists) => lists.current),
      isNot(contains(const GroupList('g2'))),
    );

    // 확인할 때까지 남고, 확인하면 풀린다.
    expect((await current()).isLost, isTrue);
    await directory.select(const DeviceList());
    await until((lists) => !lists.isLost);
  });

  test('주인을 숨긴 채 비우면 그룹이 사라진 것으로 보지 않는다', () async {
    await arrive('g1', '우리집');
    expect((await current()).current, const GroupList('g1'));

    engine.state = FakeSyncEngine.synced.copyWith(isSuspended: true);
    await removeGroup(database, 'g1');
    expect(await current(), const ShoppingLists(current: DeviceList()));

    // 같은 계정이 다시 로그인해 받는 중이다.
    engine.state = FakeSyncEngine.synced.copyWith(hasSynced: false);
    expect((await current()).isLost, isFalse);
    await arrive('g1', '우리집');
    engine.state = FakeSyncEngine.synced;
    expect((await current()).current, const GroupList('g1'));
  });

  group('읽는 사이에 바뀌면 저장하지 않고 다시 읽는다', () {
    // 그룹을 읽은 뒤, 상태를 읽는 순간에 끼어든다.
    Future<ShoppingLists> readWhile(Future<void> Function() change) {
      final stream = directory.watch();
      // 첫 구독은 변화를 듣는 데 쓰이므로 그다음 읽기에 건다.
      return Future(() async {
        final first = stream.first;
        engine.beforeRead = change;
        return await first;
      });
    }

    test('사용자가 직접 고른 것', () async {
      await arrive('g1', '우리집');
      await arrive('g2', '하우스');
      final lists = await readWhile(
        () => directory.select(const GroupList('g2')),
      );
      expect(lists.current, const GroupList('g2'));
      expect((await current()).current, const GroupList('g2'));
    });

    test('선택을 읽은 직후에 고른 것', () async {
      final afterChoice = AfterSelect('cache_current_list');
      final other = await openDatabaseWith(engine, interceptor: afterChoice);
      addTearDown(other.close);
      for (final id in ['g1', 'g2', 'g3']) {
        await arriveGroup(other, id, id, members: {'a': '엄마'});
      }
      final lists = DriftListDirectory(other);
      afterChoice.hook = () => lists.select(const GroupList('g2'));
      expect((await lists.watch().first).current, const GroupList('g2'));

      // 보던 그룹이 사라진 순간에 다른 그룹을 골랐다.
      await removeGroup(other, 'g2');
      afterChoice.hook = () => lists.select(const GroupList('g3'));
      final kept = await lists.watch().first;
      expect((kept.current, kept.isLost), (const GroupList('g3'), false));
    });

    test('도착하자마자 고른 새 그룹', () async {
      await arrive('g1', '우리집');
      await directory.select(const GroupList('g1'));
      final lists = await readWhile(() async {
        await arrive('g2', '하우스');
        await directory.select(const GroupList('g2'));
      });
      expect(lists.current, const GroupList('g2'));
      expect(lists.isLost, isFalse);
    });
  });

  test('로그인한 적이 없으면 고르기를 저장하지 않는다', () async {
    engine.state = FakeSyncEngine.synced.copyWith(
      phase: SyncPhase.off,
      ownerId: null,
    );
    await directory.select(const GroupList('g1'));
    expect(await database.select(database.currentLists).get(), isEmpty);
  });
}
