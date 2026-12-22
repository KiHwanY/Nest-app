import 'dart:developer' as developer;
import 'dart:math';

import 'package:nest/core/no_retry.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/domain/invite_code.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'groups_notifier.g.dart';

/// `failure` 가 null 이면 성공이다. 서버의 변경은 성공했지만 새 정보를 받지
/// 못했으면 `refreshed` 가 false 다.
typedef GroupResult<T> = ({T? value, GroupFailure? failure, bool refreshed});

/// 목록은 로컬 캐시로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
/// 끝까지 진행된다.
@Riverpod(retry: noRetry)
class GroupsNotifier extends _$GroupsNotifier {
  @override
  Stream<List<Group>> build(String userId) async* {
    final repository = await ref.watch(groupRepositoryProvider.future);
    yield* repository.watchGroups(userId);
  }

  /// 실패한 이유는 [groupRefresh] 로 알린다.
  Future<void> refresh() async {
    try {
      await _refresh(await ref.read(groupRepositoryProvider.future));
    } on Object catch (error) {
      _log(error);
    }
  }

  /// 서버 연결 준비부터 다시 한다.
  Future<void> retry() {
    if (state.hasError) ref.invalidate(groupRepositoryProvider);
    return refresh();
  }

  Future<NewGroupIds> newGroupIds() async =>
      (await ref.read(groupRepositoryProvider.future)).newGroupIds();

  Future<GroupResult<void>> create(GroupName name, NewGroupIds ids) =>
      _change((repository) => repository.create(name, ids));

  Future<GroupResult<String>> join(InviteCode code) =>
      _change((repository) => repository.join(code));

  Future<GroupResult<void>> rename(String groupId, GroupName name) =>
      _change((repository) => repository.rename(groupId, name));

  Future<GroupResult<Invite>> getInvite(String groupId, {bool renew = false}) =>
      _run((repository) => repository.getOrCreateInvite(groupId, renew: renew));

  Future<GroupResult<void>> revokeInvite(String groupId) =>
      _run((repository) => repository.revokeInvite(groupId));

  Future<GroupResult<void>> leave(String groupId) =>
      _change((repository) => repository.leave(groupId));

  Future<GroupResult<void>> removeMember(String groupId, String memberId) =>
      _change((repository) => repository.removeMember(groupId, memberId));

  Future<GroupResult<void>> transferOwnership(
    String groupId,
    String memberId,
  ) => _change((repository) => repository.transferOwnership(groupId, memberId));

  Future<GroupResult<void>> delete(String groupId) =>
      _change((repository) => repository.delete(groupId));

  /// 목록에 보이는 내용을 바꾸는 명령. 성공하면 새 정보를 받는다.
  Future<GroupResult<T>> _change<T>(
    Future<T> Function(GroupRepository repository) command,
  ) => _run(command, refreshAfter: true);

  Future<GroupResult<T>> _run<T>(
    Future<T> Function(GroupRepository repository) command, {
    bool refreshAfter = false,
  }) async {
    final GroupRepository repository;
    final T value;
    try {
      repository = await ref.read(groupRepositoryProvider.future);
    } on Object catch (error) {
      _log(error);
      return (value: null, failure: GroupFailure.unknown, refreshed: false);
    }
    try {
      value = await command(repository);
    } on GroupFailureException catch (error) {
      // 내가 모르는 사이에 권한이나 구성원이 바뀌었다.
      if (error.failure == GroupFailure.notAllowed) await _refresh(repository);
      return (value: null, failure: error.failure, refreshed: false);
    } on Object catch (error) {
      _log(error);
      return (value: null, failure: GroupFailure.unknown, refreshed: false);
    }
    final refreshed = !refreshAfter || await _refresh(repository);
    if (!refreshed && ref.mounted) {
      ref.read(unseenGroupChangeProvider(userId).notifier).mark();
    }
    return (value: value, failure: null, refreshed: refreshed);
  }

  int _lastStarted = 0;
  int _lastSucceeded = 0;

  /// 이 갱신이 실패했어도 나중에 시작한 갱신이 끝났으면 새 정보를 받은 것이다.
  Future<bool> _refresh(GroupRepository repository) async {
    final number = ++_lastStarted;
    try {
      await repository.refresh();
      _lastSucceeded = max(_lastSucceeded, number);
      return true;
    } on Object catch (error) {
      _log(error);
      return _lastSucceeded > number;
    }
  }

  void _log(Object error) {
    if (error is GroupFailureException) return;
    developer.log('그룹 처리 실패: ${error.runtimeType}', name: 'groups');
  }
}

/// 이 실행에서의 마지막 갱신 상태.
@Riverpod(retry: noRetry)
Stream<GroupRefresh> groupRefresh(Ref ref, String userId) async* {
  final repository = await ref.watch(groupRepositoryProvider.future);
  yield* repository.watchRefresh(userId);
}

/// 서버에는 반영됐지만 아직 목록에 보이지 않는 변경이 있는지.
@riverpod
class UnseenGroupChange extends _$UnseenGroupChange {
  @override
  bool build(String userId) {
    ref.listen(groupRefreshProvider(userId), (_, next) {
      if (next.value == GroupRefresh.done) state = false;
    });
    return false;
  }

  void mark() => state = true;
}
