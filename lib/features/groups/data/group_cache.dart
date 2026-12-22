import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:nest/core/db/app_database.dart';
import 'package:nest/features/groups/domain/group.dart';

/// 서버에서 받은 그룹 사본을 읽고 통째로 바꾼다.
final class GroupCache {
  const new(this._database);

  final AppDatabase _database;

  Stream<List<Group>> watch(String userId) =>
      _query(userId).watch().map((rows) => _toGroups(rows, userId));

  /// 방금 쓴 내용이 [watch] 로 나갈 때까지 기다린다. 기다리지 않으면 "갱신
  /// 끝남" 이 먼저 보여 그룹이 없는 것처럼 보인다. drift 가 같은 쿼리의
  /// 스트림을 공유해 먼저 구독한 화면부터 알리는 데 기댄다.
  Future<void> waitUntilWatched(String userId) async {
    final written = _toGroups(await _query(userId).get(), userId);
    await watch(userId)
        // 그 사이에 더 새로운 내용으로 바뀌면 오지 않는다. 구독까지 끝내도록
        // Future 가 아니라 스트림에 시간 제한을 건다.
        .timeout(const Duration(seconds: 1), onTimeout: (sink) => sink.close())
        .firstWhere(
          (groups) => listEquals(groups, written),
          orElse: () => const [],
        );
  }

  JoinedSelectStatement<HasResultSet, dynamic> _query(String userId) {
    final groups = _database.cachedGroups;
    final members = _database.cachedGroupMembers;
    return _database.select(groups).join([
      innerJoin(
        members,
        members.groupId.equalsExp(groups.id) &
            members.accountId.equalsExp(groups.accountId),
      ),
    ])..where(
      groups.accountId.equals(userId) &
          groups.name.isNotNull() &
          members.userId.isNotNull() &
          members.displayName.isNotNull() &
          members.role.isNotNull(),
    );
  }

  List<Group> _toGroups(List<TypedResult> rows, String userId) {
    final groups = _database.cachedGroups;
    final members = _database.cachedGroupMembers;
    final byGroup = <String, (String, List<GroupMember>)>{};
    for (final row in rows) {
      final group = row.readTable(groups);
      final member = row.readTable(members);
      byGroup
          .putIfAbsent(group.id, () => (group.name, []))
          .$2
          .add(
            GroupMember(
              userId: member.userId,
              displayName: member.displayName,
              role: _role(member.role),
            ),
          );
    }
    return [
      for (final MapEntry(key: id, value: (name, members)) in byGroup.entries)
        if (members.where((m) => m.userId == userId).firstOrNull case final me?)
          Group(
            id: id,
            name: name,
            myRole: me.role,
            members: members..sort(_compareMembers),
          ),
    ]..sort((a, b) => _compare(a.name, b.name, a.id, b.id));
  }

  /// [canWrite] 는 쓰기 직전에 트랜잭션 안에서 확인한다. 이전 계정의 행이 남아
  /// 있을 수 있으므로 계정과 무관하게 모두 지우고 넣는다.
  Future<bool> replace(
    String accountId,
    List<Map<String, dynamic>> rows, {
    required bool Function() canWrite,
  }) {
    final groups = <CachedGroupsCompanion>[];
    final members = <CachedGroupMembersCompanion>[];
    for (final row in rows) {
      final groupId = row['id'] as String;
      groups.add(
        CachedGroupsCompanion.insert(
          id: groupId,
          accountId: accountId,
          name: row['name'] as String,
        ),
      );
      for (final member
          in (row['group_members'] as List<Object?>)
              .cast<Map<String, dynamic>>()) {
        final profile = member['profiles'] as Map<String, dynamic>;
        members.add(
          CachedGroupMembersCompanion.insert(
            id: member['id'] as String,
            accountId: accountId,
            groupId: groupId,
            userId: member['user_id'] as String,
            displayName: profile['display_name'] as String,
            role: member['role'] as String,
          ),
        );
      }
    }
    return _database.transaction(() async {
      if (!canWrite()) return false;
      await _database.delete(_database.cachedGroupMembers).go();
      await _database.delete(_database.cachedGroups).go();
      for (final group in groups) {
        await _database.into(_database.cachedGroups).insert(group);
      }
      for (final member in members) {
        await _database.into(_database.cachedGroupMembers).insert(member);
      }
      return true;
    });
  }

  static GroupRole _role(String value) =>
      value == 'owner' ? GroupRole.owner : GroupRole.member;

  static int _compareMembers(GroupMember a, GroupMember b) => a.role != b.role
      ? a.role.index.compareTo(b.role.index)
      : _compare(a.displayName, b.displayName, a.userId, b.userId);

  static int _compare(String a, String b, String idA, String idB) {
    final byName = a.compareTo(b);
    return byName != 0 ? byName : idA.compareTo(idB);
  }
}
