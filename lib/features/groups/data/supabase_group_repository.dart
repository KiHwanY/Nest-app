import 'dart:async';

import 'package:nest/core/backend/backend_client.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/features/groups/data/group_rpc.dart';
import 'package:nest/features/groups/data/invite_joiner.dart';
import 'package:nest/features/groups/data/synced_groups.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/domain/invite_code.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'supabase_group_repository.g.dart';

final class SupabaseGroupRepository implements GroupRepository {
  new(
    this._client,
    this._database,
    this._ids, {
    Duration timeout = const Duration(seconds: 10),
    this._goneTimeout = const Duration(seconds: 3),
  }) : _groups = SyncedGroupReader(_database),
       _rpc = GroupRpc(_client, timeout) {
    _joiner = InviteJoiner(_rpc, _ids);
    _subscription = _client.auth.onAuthStateChange.listen(
      (state) {
        if (state.session == null) _joiner.forget();
      },
      // 오프라인에서 토큰 갱신이 실패해도 오류가 온다. 세션은 그대로다.
      onError: (Object _) {},
    );
  }

  final SupabaseClient _client;
  final GroupRpc _rpc;
  late final InviteJoiner _joiner;
  late final StreamSubscription<AuthState> _subscription;
  final AppDatabase _database;
  final SyncedGroupReader _groups;
  final IdGenerator _ids;
  final Duration _goneTimeout;

  /// 만들기 요청으로 보낸 이름들. 서버는 처음 받은 이름을 유지한다.
  final Map<String, Set<String>> _sentNames = {};

  Future<void> dispose() => _subscription.cancel();

  @override
  Stream<List<Group>> watchGroups(String userId) => _groups.watch(userId);

  @override
  Stream<GroupSync> watchSync(String userId) => _database.sync
      .watchState()
      .map(
        (state) => switch (state.phase) {
          _ when state.hasSynced && state.ownerId == userId => GroupSync.ready,
          SyncPhase.offline => GroupSync.offline,
          SyncPhase.failed => GroupSync.failed,
          _ => GroupSync.receiving,
        },
      )
      .distinct();

  @override
  Future<void> retrySync() => _database.sync.restart();

  @override
  Future<bool> waitUntil(
    bool Function(List<Group> groups) settled, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final userId = _rpc.userId;
    if (userId == null) return false;
    final result = Completer<bool>();
    void finish(bool value) {
      if (!result.isCompleted) result.complete(value);
    }

    final timer = Timer(timeout, () => finish(false));
    final subscription = watchGroups(userId).listen((groups) {
      if (settled(groups)) finish(true);
    }, onError: (Object _) => finish(false));
    try {
      return await result.future;
    } finally {
      timer.cancel();
      await subscription.cancel();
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
    try {
      await _rpc.call(function, {'group_id': groupId});
    } on GroupFailureException catch (error) {
      if (error.failure != GroupFailure.notAllowed) rethrow;
      final isGone = await waitUntil(
        (groups) => groups.every((group) => group.id != groupId),
        timeout: _goneTimeout,
      );
      if (!isGone) rethrow;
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
