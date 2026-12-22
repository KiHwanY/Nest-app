import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/domain/invite_code.dart';

import '../../../support/fake_backend.dart';
import '../../../support/test_database.dart';

const _register = 'register_invite_attempt';
const _accept = 'accept_invite';

void main() {
  late AppDatabase database;
  late FakeBackend backend;
  late SupabaseGroupRepository repository;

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
    await backend.signInAs('a');
  });

  Matcher failsWith(GroupFailure failure) => throwsA(
    isA<GroupFailureException>().having((e) => e.failure, 'failure', failure),
  );
  Never offline(http.Request _) => throw const SocketException('오프라인');

  group('참여', () {
    final code = InviteCode.tryParse('abcd-efgh')!;
    final other = InviteCode.tryParse('2222-3333')!;
    Handler status(String value, [String? groupId]) =>
        (_) => jsonReply({'status': value, 'group_id': groupId});

    setUp(() {
      backend.handlers[_register] = (_) => jsonReply(true);
      backend.handlers[_accept] = status('joined', 'g1');
    });

    test('시도를 기록한 뒤 참여한다', () async {
      expect(await repository.join(code), 'g1');
      expect(backend.names, [_register, _accept]);
      expect(backend.requests.first.body, {'code': 'ABCDEFGH'});
      expect(backend.requests.last.body['code'], 'ABCDEFGH');
      expect(backend.requests.last.body['member_id'], hasLength(36));
    });

    test('이미 구성원이어도 성공이다', () async {
      backend.handlers[_accept] = status('already_member', 'g1');
      expect(await repository.join(code), 'g1');
    });

    test('횟수를 넘으면 코드를 확인하지 않고, 다음에도 기록부터 한다', () async {
      backend.handlers[_register] = (_) => jsonReply(false);
      for (var i = 0; i < 2; i++) {
        await expectLater(
          repository.join(code),
          failsWith(GroupFailure.rateLimited),
        );
      }
      expect(backend.names, [_register, _register]);
    });

    test('틀린 코드를 다시 보내면 횟수를 쓰지 않고, 다른 코드는 기록한다', () async {
      backend.handlers[_accept] = status('invalid');
      for (final value in [code, code, other]) {
        await expectLater(
          repository.join(value),
          failsWith(GroupFailure.invalidInvite),
        );
      }
      expect(backend.names, [_register, _accept, _accept, _register, _accept]);
    });

    for (final (value, failure) in [
      ('group_full', GroupFailure.groupFull),
      ('limit_reached', GroupFailure.limitReached),
      ('new_status', GroupFailure.unknown),
    ]) {
      test('$value 는 ${failure.name} 으로 알린다', () async {
        backend.handlers[_accept] = status(value);
        await expectLater(repository.join(code), failsWith(failure));
      });
    }

    test('재시도에서 기록이 없다고 하면 기록하고 한 번만 더 확인한다', () async {
      backend.handlers[_accept] = status('group_full');
      await expectLater(
        repository.join(code),
        failsWith(GroupFailure.groupFull),
      );
      backend.requests.clear();
      backend.handlers[_accept] = (_) => rejected('attempt_required');

      await expectLater(repository.join(code), failsWith(GroupFailure.unknown));

      expect(backend.names, [_accept, _register, _accept]);
    });

    test('기록의 응답을 잃으면 멈추고, 재시도는 확인부터 한다', () async {
      backend.handlers[_register] = offline;
      await expectLater(repository.join(code), failsWith(GroupFailure.offline));
      expect(backend.names, [_register]);
      backend.requests.clear();

      expect(await repository.join(code), 'g1');
      expect(backend.names, [_accept]);
    });

    test('참여한 뒤 응답을 잃어도 재시도가 성공한다', () async {
      backend.handlers[_accept] = offline;
      await expectLater(repository.join(code), failsWith(GroupFailure.offline));
      backend.requests.clear();

      var calls = 0;
      backend.handlers[_accept] = (request) => calls++ == 0
          ? rejected('attempt_required')
          : jsonReply({'status': 'already_member', 'group_id': 'g1'});

      expect(await repository.join(code), 'g1');
      expect(backend.names, [_accept, _register, _accept]);
    });

    test('거부되면 다음 시도에 새 member_id 를 쓴다', () async {
      backend.handlers[_accept] = (_) => rejected('not_allowed');
      for (var i = 0; i < 2; i++) {
        await expectLater(
          repository.join(code),
          failsWith(GroupFailure.unknown),
        );
      }
      final ids = {
        for (final request in backend.requests)
          if (request.name == _accept) request.body['member_id'],
      };
      expect(ids, hasLength(2));
    });

    test('기록과 확인 사이에 계정이 바뀌면 보내지 않는다', () async {
      final response = Completer<http.Response>();
      backend.handlers[_register] = (_) => response.future;
      final failure = expectLater(
        repository.join(code),
        failsWith(GroupFailure.signedOut),
      );
      await pumpEventQueue();
      await backend.signInAs('c');
      response.complete(jsonReply(true));

      await failure;
      expect(backend.names, [_register]);
    });

    test('계정이 바뀌면 같은 코드도 기록부터 한다', () async {
      backend.handlers[_accept] = status('invalid');
      await expectLater(
        repository.join(code),
        failsWith(GroupFailure.invalidInvite),
      );
      await backend.signInAs('c');
      backend.requests.clear();
      await expectLater(
        repository.join(code),
        failsWith(GroupFailure.invalidInvite),
      );
      expect(backend.names, [_register, _accept]);
    });
  });

  group('만들기', () {
    final name = GroupName.tryParse('우리집')!;

    for (final (retryName, expected) in [
      ('우리집', ['create_group', 'create_group']),
      ('새집', ['create_group', 'create_group', 'rename_group']),
    ]) {
      test('응답을 잃은 뒤 "$retryName" 으로 다시 보낸다', () async {
        final ids = repository.newGroupIds();
        expect(ids.groupId, isNot(ids.memberId));
        backend.handlers['create_group'] = offline;
        await expectLater(
          repository.create(name, ids),
          failsWith(GroupFailure.offline),
        );
        backend.handlers.clear();

        await repository.create(GroupName.tryParse(retryName)!, ids);

        expect(backend.names, expected);
        for (final request in backend.requests.take(2)) {
          expect(request.body['group_id'], ids.groupId);
          expect(request.body['member_id'], ids.memberId);
        }
        expect(backend.requests.last.body['name'], retryName);
      });
    }
  });

  group('나가기와 삭제', () {
    setUp(() async {
      backend.handlers['groups'] = (_) => jsonReply([
        groupRow('g1', '우리집', members: {'a': '엄마'}),
      ]);
      await repository.refresh();
      backend.handlers['leave_group'] = backend.handlers['delete_group'] = (
        _,
      ) => rejected('not_allowed');
    });

    test('거부됐어도 그룹이 이미 없으면 성공이다', () async {
      backend.handlers['groups'] = (_) => jsonReply(<Object?>[]);
      await repository.leave('g1');
      await repository.delete('g1');
    });

    test('그룹이 남아 있거나 확인하지 못하면 거부를 알린다', () async {
      await expectLater(
        repository.delete('g1'),
        failsWith(GroupFailure.notAllowed),
      );
      backend.handlers['groups'] = offline;
      await expectLater(
        repository.leave('g1'),
        failsWith(GroupFailure.notAllowed),
      );
    });
  });

  test('초대 코드를 읽고, 모르는 형식이면 실패로 본다', () async {
    Map<String, Object?> row(String code) => {
      'code': code,
      'expires_at': '2026-12-29T09:00:00+00:00',
      'remaining_uses': 10,
    };
    backend.handlers['get_or_create_invite'] = (_) =>
        jsonReply([row('ABCDEFGH')]);
    final invite = await repository.getOrCreateInvite('g1', renew: true);
    expect(invite.code.formatted, 'ABCD-EFGH');
    expect(invite.expiresAt, DateTime.utc(2026, 12, 29, 9));
    expect(invite.remainingUses, 10);
    expect(backend.requests.single.body, {'group_id': 'g1', 'renew': true});

    backend.handlers['get_or_create_invite'] = (_) => jsonReply([row('?')]);
    await expectLater(
      repository.getOrCreateInvite('g1'),
      failsWith(GroupFailure.unknown),
    );
  });

  test('오류를 종류로 구분한다', () async {
    for (final (reason, failure) in [
      ('not_allowed', GroupFailure.notAllowed),
      ('owner_must_transfer', GroupFailure.ownerMustTransfer),
      ('limit_reached', GroupFailure.limitReached),
      ('profile_required', GroupFailure.unknown),
    ]) {
      backend.handlers['remove_member'] = (_) => rejected(reason);
      await expectLater(
        repository.removeMember('g1', 'b'),
        failsWith(failure),
        reason: reason,
      );
    }
    backend.handlers['remove_member'] = (_) =>
        Completer<http.Response>().future;
    await expectLater(
      repository.removeMember('g1', 'b'),
      failsWith(GroupFailure.offline),
    );
  });

  test('서버가 계정이 없다고 하면 로그아웃한다', () async {
    backend.handlers['transfer_ownership'] = (_) =>
        rejected('not_authenticated');
    await expectLater(
      repository.transferOwnership('g1', 'b'),
      failsWith(GroupFailure.signedOut),
    );
    expect(backend.client.auth.currentUser, isNull);
    await expectLater(repository.refresh(), failsWith(GroupFailure.signedOut));
  });
}
