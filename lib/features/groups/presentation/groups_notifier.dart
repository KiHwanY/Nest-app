import 'dart:async';
import 'dart:developer' as developer;

import 'package:nest/core/no_retry.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/domain/invite_code.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'groups_notifier.g.dart';

/// `failure` 가 null 이면 성공이다. 서버의 변경은 성공했지만 결과가 아직
/// 이 기기에 도착하지 않았으면 `hasArrived` 가 false 다.
typedef GroupResult<T> = ({T? value, GroupFailure? failure, bool hasArrived});

/// 목록은 로컬 DB 로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
/// 끝까지 진행된다.
@Riverpod(retry: noRetry)
class GroupsNotifier extends _$GroupsNotifier {
  @override
  Stream<List<Group>> build(String userId) async* {
    final repository = await ref.watch(groupRepositoryProvider.future);
    yield* repository.watchGroups(userId);
  }

  /// 읽기에 실패했으면 서버 연결 준비부터, 아니면 동기화만 다시 시도한다.
  Future<void> retry() async {
    if (state.hasError) return ref.invalidate(groupRepositoryProvider);
    try {
      await (await ref.read(groupRepositoryProvider.future)).retrySync();
    } on Object catch (error) {
      _log(error);
    }
  }

  Future<NewGroupIds> newGroupIds() async =>
      (await ref.read(groupRepositoryProvider.future)).newGroupIds();

  Future<GroupResult<void>> create(GroupName name, NewGroupIds ids) => _change(
    (repository) => repository.create(name, ids),
    (groups, _) => _find(groups, ids.groupId) != null,
  );

  Future<GroupResult<String>> join(InviteCode code) => _change(
    (repository) => repository.join(code),
    (groups, groupId) => _find(groups, groupId) != null,
  );

  Future<GroupResult<void>> rename(String groupId, GroupName name) =>
      _changeGroup(
        groupId,
        (repository) => repository.rename(groupId, name),
        (group) => group.name == name.value,
      );

  Future<GroupResult<Invite>> getInvite(String groupId, {bool renew = false}) =>
      _run((repository) => repository.getOrCreateInvite(groupId, renew: renew));

  Future<GroupResult<void>> revokeInvite(String groupId) =>
      _run((repository) => repository.revokeInvite(groupId));

  Future<GroupResult<void>> leave(String groupId) => _changeGroup(
    groupId,
    (repository) => repository.leave(groupId),
    (_) => false,
  );

  Future<GroupResult<void>> removeMember(String groupId, String memberId) =>
      _changeGroup(
        groupId,
        (repository) => repository.removeMember(groupId, memberId),
        (group) => group.members.every((m) => m.userId != memberId),
      );

  Future<GroupResult<void>> transferOwnership(
    String groupId,
    String memberId,
  ) => _changeGroup(
    groupId,
    (repository) => repository.transferOwnership(groupId, memberId),
    (group) => group.myRole == GroupRole.member,
  );

  Future<GroupResult<void>> delete(String groupId) => _changeGroup(
    groupId,
    (repository) => repository.delete(groupId),
    (_) => false,
  );

  static Group? _find(List<Group> groups, String id) =>
      groups.where((group) => group.id == id).firstOrNull;

  /// 기다리는 사이에 그룹이 사라져도 더 기다릴 것이 없다.
  Future<GroupResult<void>> _changeGroup(
    String groupId,
    Future<void> Function(GroupRepository repository) command,
    bool Function(Group group) isSettled,
  ) => _change(command, (groups, _) {
    final group = _find(groups, groupId);
    return group == null || isSettled(group);
  });

  /// 목록에 보이는 내용을 바꾸는 명령. 성공하면 결과가 도착하기를 기다린다.
  Future<GroupResult<T>> _change<T>(
    Future<T> Function(GroupRepository repository) command,
    bool Function(List<Group> groups, T value) isSettled,
  ) => _run(command, isSettled: isSettled);

  Future<GroupResult<T>> _run<T>(
    Future<T> Function(GroupRepository repository) command, {
    bool Function(List<Group> groups, T value)? isSettled,
  }) async {
    try {
      final repository = await ref.read(groupRepositoryProvider.future);
      final value = await command(repository);
      if (isSettled == null) {
        return (value: value, failure: null, hasArrived: true);
      }
      bool settled(List<Group> groups) => isSettled(groups, value);
      final hasArrived = await repository.waitUntil(settled);
      if (!hasArrived && ref.mounted) {
        ref.read(unseenGroupChangeProvider(userId).notifier).add(settled);
      }
      return (value: value, failure: null, hasArrived: hasArrived);
    } on GroupFailureException catch (error) {
      return (value: null, failure: error.failure, hasArrived: false);
    } on Object catch (error) {
      _log(error);
      return (value: null, failure: GroupFailure.unknown, hasArrived: false);
    }
  }

  void _log(Object error) =>
      developer.log('그룹 처리 실패: ${error.runtimeType}', name: 'groups');
}

@Riverpod(retry: noRetry)
Stream<GroupSync> groupSync(Ref ref, String userId) async* {
  final repository = await ref.watch(groupRepositoryProvider.future);
  yield* repository.watchSync(userId);
}

@Riverpod(retry: noRetry)
Stream<List<Group>> _arrivedGroups(Ref ref, String userId) async* {
  final repository = await ref.watch(groupRepositoryProvider.future);
  yield* repository.watchGroups(userId);
}

/// 서버에는 반영됐지만 아직 목록에 보이지 않는 변경이 있는지.
@riverpod
class UnseenGroupChange extends _$UnseenGroupChange {
  /// 도착하기 전에 또 바뀌면 조건이 끝내 참이 되지 않을 수 있다.
  static const _expiry = Duration(minutes: 1);

  final List<bool Function(List<Group> groups)> _pending = [];
  Timer? _timer;

  @override
  bool build(String userId) {
    ref.onDispose(() => _timer?.cancel());
    // GroupsNotifier 가 이 provider 를 부르므로 서로 물리지 않게 따로 듣는다.
    ref.listen(_arrivedGroupsProvider(userId), (_, next) {
      if (next.value case final groups?) {
        _pending.removeWhere((isSettled) => isSettled(groups));
        state = _pending.isNotEmpty;
      }
    });
    return false;
  }

  /// [isSettled] 가 참이 되면 도착한 것이다.
  void add(bool Function(List<Group> groups) isSettled) {
    // 기다리기를 그만둔 직후에 이미 도착했을 수 있다.
    final groups = ref.read(_arrivedGroupsProvider(userId)).value;
    if (groups != null && isSettled(groups)) return;
    _pending.add(isSettled);
    state = true;
    _timer?.cancel();
    _timer = Timer(_expiry, () {
      _pending.clear();
      state = false;
    });
  }
}
