import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/invite_code.dart';

typedef NewGroupIds = ({String groupId, String memberId});

/// 이 계정의 그룹 정보를 받았는지. 한 번 받았으면 그 뒤 오프라인이어도
/// [ready] 다.
enum GroupSync { receiving, offline, failed, ready }

/// 조회는 동기화된 로컬 DB 만 읽는다. 변경은 권한이 바뀌는 일이라 서버가
/// 판정하며, 결과는 동기화로 도착한 뒤에 보인다. 실패하면
/// [GroupFailureException] 을 던진다.
abstract interface class GroupRepository {
  Stream<List<Group>> watchGroups(String userId);

  /// 구독하면 현재 상태부터 알린다.
  Stream<GroupSync> watchSync(String userId);

  /// 동기화 연결을 지금 다시 시도한다.
  Future<void> retrySync();

  /// 내 그룹이 [settled] 를 만족할 때까지 기다린다. [timeout] 을 넘기면 false.
  Future<bool> waitUntil(
    bool Function(List<Group> groups) settled, {
    Duration timeout,
  });

  NewGroupIds newGroupIds();

  /// 응답을 받지 못해 다시 보낼 때는 같은 [ids] 를 쓴다.
  Future<void> create(GroupName name, NewGroupIds ids);

  Future<void> rename(String groupId, GroupName name);

  /// 쓸 수 있는 코드가 없거나 [renew] 이면 새로 만든다.
  Future<Invite> getOrCreateInvite(String groupId, {bool renew = false});

  Future<void> revokeInvite(String groupId);

  /// 참여한 그룹의 id. 이미 구성원이어도 성공이다.
  Future<String> join(InviteCode code);

  Future<void> leave(String groupId);

  Future<void> removeMember(String groupId, String userId);

  Future<void> transferOwnership(String groupId, String userId);

  Future<void> delete(String groupId);
}

enum GroupFailure {
  /// 서버에 닿지 못했거나 응답을 받지 못했다.
  offline,

  /// 로그인이 풀렸거나 그 사이에 계정이 바뀌었다.
  signedOut,
  notAllowed,
  ownerMustTransfer,
  invalidInvite,
  rateLimited,
  groupFull,
  limitReached,
  unknown,
}

final class GroupFailureException implements Exception {
  const new(this.failure);

  final GroupFailure failure;

  @override
  String toString() => 'GroupFailureException(${failure.name})';
}
