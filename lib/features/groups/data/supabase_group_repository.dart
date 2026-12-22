import 'dart:async';

import 'package:nest/core/backend/backend_client.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/features/groups/data/group_cache.dart';
import 'package:nest/features/groups/data/group_error_mapper.dart';
import 'package:nest/features/groups/data/group_rpc.dart';
import 'package:nest/features/groups/data/invite_joiner.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/domain/invite_code.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'supabase_group_repository.g.dart';

final class SupabaseGroupRepository implements GroupRepository {
  new(
    this._client,
    AppDatabase database,
    this._ids, {
    this._timeout = const Duration(seconds: 10),
  }) : _cache = GroupCache(database),
       _rpc = GroupRpc(_client, _timeout) {
    _joiner = InviteJoiner(_rpc, _ids);
    _subscription = _client.auth.onAuthStateChange.listen(
      (state) {
        if (state.session != null) return;
        // 로그아웃하면 사본도 비워진다. 다시 로그인했을 때 "그룹 없음" 으로
        // 보이지 않게 처음 상태로 돌린다.
        _joiner.forget();
        _refresh = (userId: null, state: GroupRefresh.idle);
        _changes.add(null);
      },
      // 오프라인에서 토큰 갱신이 실패해도 오류가 온다. 세션은 그대로다.
      onError: (Object _) {},
    );
  }

  final SupabaseClient _client;
  final GroupRpc _rpc;
  late final InviteJoiner _joiner;
  late final StreamSubscription<AuthState> _subscription;
  final GroupCache _cache;
  final IdGenerator _ids;
  final Duration _timeout;
  final StreamController<void> _changes = StreamController.broadcast();

  /// 갱신마다 번호를 매긴다. 이미 반영한 것보다 새것만 쓰므로, 변경 전에 떠난
  /// 갱신이 늦게 와도 변경 결과를 덮지 못한다.
  int _lastStarted = 0;
  int _lastApplied = 0;
  ({String? userId, GroupRefresh state}) _refresh = (
    userId: null,
    state: GroupRefresh.idle,
  );

  /// 만들기 요청으로 보낸 이름들. 서버는 처음 받은 이름을 유지한다.
  final Map<String, Set<String>> _sentNames = {};

  Future<void> dispose() async {
    await _subscription.cancel();
    await _changes.close();
  }

  @override
  Stream<List<Group>> watchGroups(String userId) => _cache.watch(userId);

  @override
  Stream<GroupRefresh> watchRefresh(String userId) =>
      Stream<GroupRefresh>.multi((listener) {
        GroupRefresh current() =>
            _refresh.userId == userId ? _refresh.state : GroupRefresh.idle;
        listener.add(current());
        final subscription = _changes.stream.listen(
          (_) => listener.add(current()),
          onDone: listener.close,
        );
        listener.onCancel = subscription.cancel;
      }).distinct();

  void _setRefresh(String userId, GroupRefresh state) {
    _refresh = (userId: userId, state: state);
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Future<void> refresh() async {
    final userId = _rpc.requireUser();
    final number = ++_lastStarted;
    _setRefresh(userId, GroupRefresh.running);
    var result = GroupRefresh.failed;
    try {
      final rows = await _client
          .from('groups')
          .select(
            'id, name, group_members(id, user_id, role, '
            'profiles(display_name))',
          )
          .isFilter('deleted_at', null)
          // 나간 구성원의 행도 읽을 수 있으므로 직접 뺀다.
          .isFilter('group_members.deleted_at', null)
          .retry(enabled: false)
          .timeout(_timeout);
      final isApplied = await _cache.replace(
        userId,
        rows,
        canWrite: () => _rpc.userId == userId && number > _lastApplied,
      );
      if (isApplied) {
        _lastApplied = number;
        await _cache.waitUntilWatched(userId);
      }
      result = GroupRefresh.done;
    } on Object catch (error) {
      final failure = toGroupFailure(error);
      if (failure.failure == GroupFailure.offline) {
        result = GroupRefresh.offline;
      }
      throw failure;
    } finally {
      // 더 새로운 갱신이 있으면 그 결과가 상태를 정한다.
      if (number == _lastStarted && _rpc.userId == userId) {
        _setRefresh(userId, result);
      }
    }
  }

  @override
  NewGroupIds newGroupIds() => (groupId: _ids.newId(), memberId: _ids.newId());

  @override
  Future<void> create(GroupName name, NewGroupIds ids) async {
    final sent = _sentNames.putIfAbsent(ids.groupId, () => {})..add(name.value);
    await _rpc.call('create_group', {
      'group_id': ids.groupId,
      'member_id': ids.memberId,
      'name': name.value,
    });
    // 응답을 받지 못한 뒤 이름을 고쳐 다시 보냈다.
    if (sent.length > 1) await rename(ids.groupId, name);
    _sentNames.remove(ids.groupId);
  }

  @override
  Future<void> rename(String groupId, GroupName name) =>
      _rpc.call('rename_group', {'group_id': groupId, 'name': name.value});

  @override
  Future<Invite> getOrCreateInvite(String groupId, {bool renew = false}) async {
    final rows = await _rpc.call('get_or_create_invite', {
      'group_id': groupId,
      'renew': renew,
    });
    if (rows case [
      {
        'code': final String code,
        'expires_at': final String expiresAt,
        'remaining_uses': final int remainingUses,
      },
    ]) {
      if (InviteCode.tryParse(code) case final code?) {
        return Invite(
          code: code,
          expiresAt: DateTime.parse(expiresAt),
          remainingUses: remainingUses,
        );
      }
    }
    throw const GroupFailureException(GroupFailure.unknown);
  }

  @override
  Future<void> revokeInvite(String groupId) =>
      _rpc.call('revoke_invite', {'group_id': groupId});

  @override
  Future<String> join(InviteCode code) => _joiner.join(code);

  @override
  Future<void> leave(String groupId) => _exit('leave_group', groupId);

  @override
  Future<void> delete(String groupId) => _exit('delete_group', groupId);

  /// 응답만 받지 못하고 이미 처리됐으면 다시 보낼 때 거부된다. 그룹이 사라졌는지
  /// 확인해 성공으로 본다.
  Future<void> _exit(String function, String groupId) async {
    final userId = _rpc.requireUser();
    try {
      await _rpc.call(function, {'group_id': groupId});
    } on GroupFailureException catch (error) {
      if (error.failure != GroupFailure.notAllowed) rethrow;
      try {
        await refresh();
      } on GroupFailureException {
        throw error;
      }
      final groups = await watchGroups(userId).first;
      if (_rpc.userId != userId || groups.any((g) => g.id == groupId)) rethrow;
    }
  }

  @override
  Future<void> removeMember(String groupId, String userId) =>
      _rpc.call('remove_member', {'group_id': groupId, 'user_id': userId});

  @override
  Future<void> transferOwnership(String groupId, String userId) =>
      _rpc.call('transfer_ownership', {'group_id': groupId, 'user_id': userId});
}

/// 로그인한 화면에서만 읽으므로 서버 설정이 없는 경우는 오류로 둔다.
@Riverpod(keepAlive: true, retry: noRetry)
Future<GroupRepository> groupRepository(Ref ref) async {
  final client = await ref.watch(backendClientProvider.future);
  if (client == null) throw StateError('서버 설정이 없다');
  final ids = ref.watch(idGeneratorProvider);
  final database = await ref.watch(appDatabaseProvider.future);
  if (!ref.mounted) throw StateError('여는 중에 provider 가 정리됨');
  final repository = SupabaseGroupRepository(client, database, ids);
  ref.onDispose(repository.dispose);
  return repository;
}
