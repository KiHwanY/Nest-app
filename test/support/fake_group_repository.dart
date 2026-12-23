import 'dart:async';

import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/domain/invite_code.dart';

/// 메모리에서 도는 그룹. 실제 저장소처럼 변경은 [server] 에 반영되고 [deliver]
/// 를 거쳐야 화면에 보인다. 로그인한 사용자는 `a` 다.
final class FakeGroupRepository implements GroupRepository {
  new({List<Group> server = const [], this._sync = GroupSync.ready})
    : server = [...server],
      _local = [...server];

  static const me = GroupMember(
    userId: 'a',
    displayName: '엄마',
    role: GroupRole.owner,
  );
  static const dad = GroupMember(
    userId: 'b',
    displayName: '아빠',
    role: GroupRole.member,
  );
  static final invite = Invite(
    code: InviteCode.tryParse('ABCDEFGH')!,
    expiresAt: DateTime(2026, 12, 29, 9),
    remainingUses: 10,
  );
  static final Invite renewed = invite.copyWith(
    code: InviteCode.tryParse('22223333')!,
  );

  /// 내가 소유한 그룹.
  static const home = Group(
    id: 'g1',
    name: '우리집',
    myRole: GroupRole.owner,
    members: [me, dad],
  );

  /// 아빠가 소유한 그룹.
  static final Group cabin = Group(
    id: 'g2',
    name: '주말집',
    myRole: GroupRole.member,
    members: [
      dad.copyWith(role: GroupRole.owner),
      me.copyWith(role: GroupRole.member),
    ],
  );

  List<Group> server;
  List<Group> _local;
  GroupSync _sync;
  final StreamController<void> _changes = StreamController.broadcast();

  /// null 이 아니면 변경이 이 이유로 실패한다.
  GroupFailure? failure;

  /// false 이면 변경이 도착하지 않는다.
  bool isDelivering = true;

  /// null 이 아니면 변경이 이것을 기다린다.
  Completer<void>? gate;

  final List<String> calls = [];
  final List<NewGroupIds> createdIds = [];
  int retries = 0;
  int _sequence = 0;

  @override
  Stream<List<Group>> watchGroups(String userId) =>
      _watch(() => userId == me.userId ? _local : const []);

  @override
  Stream<GroupSync> watchSync(String userId) => _watch(() => _sync);

  Stream<T> _watch<T>(T Function() read) => Stream.multi((listener) {
    listener.add(read());
    final subscription = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = subscription.cancel;
  });

  GroupSync get sync => _sync;
  set sync(GroupSync value) {
    _sync = value;
    _changes.add(null);
  }

  /// 서버의 상태가 이 기기에 도착한다.
  void deliver() {
    _local = [...server];
    _changes.add(null);
  }

  @override
  Future<void> retrySync() async => retries++;

  @override
  Future<bool> waitUntil(
    bool Function(List<Group> groups) settled, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    if (isDelivering) deliver();
    return settled(_local);
  }

  Future<void> _run(String name) async {
    calls.add(name);
    await gate?.future;
    if (failure case final failure?) throw GroupFailureException(failure);
  }

  void _update(String id, Group Function(Group group) change) => server = [
    for (final group in server)
      if (group.id == id) change(group) else group,
  ];

  @override
  NewGroupIds newGroupIds() {
    final number = _sequence++;
    return (groupId: 'new-$number', memberId: 'member-$number');
  }

  @override
  Future<void> create(GroupName name, NewGroupIds ids) async {
    createdIds.add(ids);
    await _run('create ${name.value}');
    server.add(
      Group(
        id: ids.groupId,
        name: name.value,
        myRole: GroupRole.owner,
        members: const [me],
      ),
    );
  }

  @override
  Future<void> rename(String groupId, GroupName name) async {
    await _run('rename ${name.value}');
    _update(groupId, (group) => group.copyWith(name: name.value));
  }

  @override
  Future<Invite> getOrCreateInvite(String groupId, {bool renew = false}) async {
    await _run(renew ? 'renew' : 'invite');
    return renew ? renewed : invite;
  }

  @override
  Future<void> revokeInvite(String groupId) => _run('revoke');

  @override
  Future<String> join(InviteCode code) async {
    await _run('join ${code.value}');
    server.add(cabin);
    return cabin.id;
  }

  void _drop(String id) =>
      server = [...server.where((group) => group.id != id)];

  @override
  Future<void> leave(String groupId) async {
    await _run('leave');
    _drop(groupId);
  }

  @override
  Future<void> delete(String groupId) async {
    await _run('delete');
    _drop(groupId);
  }

  @override
  Future<void> removeMember(String groupId, String userId) async {
    await _run('remove $userId');
    _update(
      groupId,
      (group) => group.copyWith(
        members: [...group.members.where((m) => m.userId != userId)],
      ),
    );
  }

  @override
  Future<void> transferOwnership(String groupId, String userId) async {
    await _run('transfer $userId');
    _update(
      groupId,
      (group) => group.copyWith(
        myRole: GroupRole.member,
        members: [
          for (final member in group.members)
            member.copyWith(
              role: member.userId == userId
                  ? GroupRole.owner
                  : GroupRole.member,
            ),
        ],
      ),
    );
  }
}
