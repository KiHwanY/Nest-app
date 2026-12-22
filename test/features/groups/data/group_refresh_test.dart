import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';

import '../../../support/fake_backend.dart';
import '../../../support/fake_clock.dart';
import '../../../support/test_database.dart';

void main() {
  late AppDatabase database;
  late FakeBackend backend;
  late SupabaseGroupRepository repository;

  Handler serving(List<Map<String, Object?>> rows) =>
      (_) => jsonReply(rows);
  final homeOfA = groupRow('g1', '우리집', members: {'a': '엄마', 'b': '아빠'});
  final homeOfC = groupRow('g2', '이웃집', members: {'c': '이웃'});

  setUp(() async {
    database = await openTestDatabase(createTemporaryDatabasePath());
    backend = FakeBackend();
    repository = SupabaseGroupRepository(
      backend.client,
      database,
      UuidV7IdGenerator(),
      timeout: const Duration(milliseconds: 200),
    );
    addTearDown(() async {
      await repository.dispose();
      await backend.client.dispose();
      await database.close();
    });
  });

  Future<List<Group>> groups(String userId) =>
      repository.watchGroups(userId).first;
  Future<GroupRefresh> state(String userId) =>
      repository.watchRefresh(userId).first;
  Future<int> cachedRows() async =>
      (await database.select(database.cachedGroups).get()).length +
      (await database.select(database.cachedGroupMembers).get()).length +
      (await database.select(database.cachedProfiles).get()).length;
  Matcher failsWith(GroupFailure failure) => throwsA(
    isA<GroupFailureException>().having((e) => e.failure, 'failure', failure),
  );

  test('서버의 그룹을 캐시에 넣고 캐시에서 읽는다', () async {
    late Uri url;
    backend.handlers['groups'] = (request) {
      url = request.url;
      return jsonReply([
        groupRow('g3', '하우스', members: {'z': '지우', 'a': '엄마', 'b': '가영'}),
        homeOfA,
      ]);
    };
    await backend.signInAs('a');
    expect(await state('a'), GroupRefresh.idle);

    await repository.refresh();

    expect(url.queryParameters['deleted_at'], 'is.null');
    expect(url.queryParameters['group_members.deleted_at'], 'is.null');
    expect(await state('a'), GroupRefresh.done);
    expect(await groups('a'), [
      const Group(
        id: 'g1',
        name: '우리집',
        myRole: GroupRole.owner,
        members: [
          GroupMember(userId: 'a', displayName: '엄마', role: GroupRole.owner),
          GroupMember(userId: 'b', displayName: '아빠', role: GroupRole.member),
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

    backend.handlers['groups'] = serving([]);
    await repository.refresh();
    expect(await groups('a'), isEmpty);
    expect(await cachedRows(), 0);
  });

  test('"갱신 끝남" 은 목록이 나간 뒤에 알린다', () async {
    await backend.signInAs('a');
    var shown = <Group>[];
    var refresh = GroupRefresh.idle;
    final wrong = <String>[];
    var expected = <String>[];
    void check() {
      final names = [for (final group in shown) group.name];
      if (refresh == GroupRefresh.done && '$names' != '$expected') {
        wrong.add('$names');
      }
    }

    final subscriptions = [
      repository.watchGroups('a').listen((groups) {
        shown = groups;
        check();
      }),
      repository.watchRefresh('a').listen((state) {
        refresh = state;
        check();
      }),
    ];
    for (var i = 0; i < 20; i++) {
      final name = '집$i';
      backend.handlers['groups'] = (_) {
        expected = [name];
        return jsonReply([
          groupRow('g1', name, members: {'a': '엄마'}),
        ]);
      };
      await repository.refresh();
      expect([for (final group in shown) group.name], [name]);
    }
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
    expect(wrong, isEmpty);
  });

  test('갱신이 실패하면 캐시를 유지하고 이유를 구분한다', () async {
    backend.handlers['groups'] = serving([homeOfA]);
    await backend.signInAs('a');
    await repository.refresh();
    backend.requests.clear();

    backend.handlers['groups'] = (_) => throw const SocketException('오프라인');
    await expectLater(repository.refresh(), failsWith(GroupFailure.offline));
    expect(await state('a'), GroupRefresh.offline);
    expect(backend.names, ['groups'], reason: '자동 재시도를 하지 않는다');

    backend.handlers['groups'] = (_) => jsonReply({'message': 'x'}, 500);
    await expectLater(repository.refresh(), failsWith(GroupFailure.unknown));
    expect(await state('a'), GroupRefresh.failed);
    expect(await groups('a'), hasLength(1));
  });

  group('계정 격리', () {
    late SupabaseAuthRepository auth;

    setUp(() async {
      auth = SupabaseAuthRepository(
        backend.client,
        database,
        timeout: const Duration(milliseconds: 200),
      );
      addTearDown(auth.dispose);
      final shopping = DriftShoppingRepository(
        database,
        UuidV7IdGenerator(),
        FakeClock(),
      );
      await shopping.add(ShoppingItemInput.parse(name: '우유'));
      // DB 를 닫기 전에 확인한다.
      addTearDown(() async {
        expect((await shopping.watchItems().first).single.name, '우유');
      });
      backend.handlers['profiles'] = (_) => jsonReply([
        {'display_name': '엄마', 'deleted_at': null},
      ]);
      backend.handlers['groups'] = serving([homeOfA]);
      await backend.signInAs('a');
      await auth.refreshProfile();
      await repository.refresh();
      expect(await cachedRows(), 4);
    });

    test('그룹 저장소가 없어도 로그아웃하면 사본을 모두 지운다', () async {
      await repository.dispose();
      await auth.signOut();
      expect(await cachedRows(), 0);
    });

    test('서버가 세션을 거부해도 사본을 모두 지운다', () async {
      backend.handlers['token'] = (_) => jsonReply({
        'code': 400,
        'error_code': 'refresh_token_not_found',
        'msg': 'Invalid Refresh Token',
      }, 400);
      await expectLater(
        backend.client.auth.refreshSession(),
        throwsA(anything),
      );
      for (var i = 0; i < 50 && await cachedRows() > 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await cachedRows(), 0);
    });

    test('로그아웃하면 갱신 상태도 처음으로 돌아간다', () async {
      expect(await state('a'), GroupRefresh.done);
      await auth.signOut();
      await backend.signInAs('a');
      expect(await state('a'), GroupRefresh.idle);
    });

    test('다른 계정으로 바뀐 뒤 도착한 응답은 버린다', () async {
      final response = Completer<http.Response>();
      backend.handlers['groups'] = (_) => response.future;
      final late = repository.refresh();
      await pumpEventQueue();
      await auth.signOut();
      await backend.signInAs('c');

      response.complete(jsonReply([homeOfA]));
      await late;

      expect(await cachedRows(), 0);
      expect(await state('c'), GroupRefresh.idle);
    });

    test('이전 계정의 행이 남아 있어도 보이지 않고 갱신 때 지워진다', () async {
      await auth.dispose();
      await backend.signInAs('c');
      expect(await groups('c'), isEmpty);

      backend.handlers['groups'] = serving([homeOfC]);
      await repository.refresh();

      expect((await groups('c')).single.name, '이웃집');
      expect(await groups('a'), isEmpty);
      final rows = await database.select(database.cachedGroups).get();
      expect(rows.map((row) => row.accountId), ['c']);
    });
  });

  group('갱신 순서', () {
    late List<Completer<http.Response>> pending;

    setUp(() async {
      pending = [];
      backend.handlers['groups'] = (_) {
        final response = Completer<http.Response>();
        pending.add(response);
        return response.future;
      };
      await backend.signInAs('a');
    });

    http.Response named(String name) => jsonReply([
      groupRow('g1', name, members: {'a': '엄마'}),
    ]);

    test('변경 전에 떠난 갱신이 늦게 와도 새 이름을 덮지 않는다', () async {
      final first = repository.refresh();
      await pumpEventQueue();
      await repository.rename('g1', GroupName.tryParse('새 이름')!);
      final second = repository.refresh();
      await pumpEventQueue();

      pending[1].complete(named('새 이름'));
      await second;
      pending[0].complete(named('옛 이름'));
      await first;

      expect((await groups('a')).single.name, '새 이름');
      expect(await state('a'), GroupRefresh.done);
    });

    test('나중 갱신이 실패하면 먼저 떠난 갱신의 결과를 쓴다', () async {
      final first = repository.refresh();
      await pumpEventQueue();
      final second = repository.refresh();
      await pumpEventQueue();

      final failure = expectLater(second, failsWith(GroupFailure.offline));
      pending[1].completeError(const SocketException('오프라인'));
      await failure;
      pending[0].complete(named('우리집'));
      await first;

      expect((await groups('a')).single.name, '우리집');
      expect(await state('a'), GroupRefresh.offline);
    });
  });
}
