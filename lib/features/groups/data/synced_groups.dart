import 'package:drift/drift.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/features/groups/domain/group.dart';

/// 동기화된 그룹을 읽는다. 받기는 동기화 엔진이 한다.
final class SyncedGroupReader {
  const new(this._database);

  final AppDatabase _database;

  /// [userId] 가 지금 구성원인 그룹. 이름순.
  Stream<List<Group>> watch(String userId) {
    final groups = _database.syncedGroups;
    final members = _database.syncedGroupMembers;
    final profiles = _database.syncedProfiles;
    final query =
        _database.select(groups).join([
          innerJoin(members, members.groupId.equalsExp(groups.id)),
          innerJoin(profiles, profiles.id.equalsExp(members.userId)),
        ])..where(
          groups.name.isNotNull() &
              members.role.isNotNull() &
              profiles.displayName.isNotNull(),
        );
    return query.watch().map((rows) => _toGroups(rows, userId));
  }

  List<Group> _toGroups(List<TypedResult> rows, String userId) {
    final byGroup = <String, (String, List<GroupMember>)>{};
    for (final row in rows) {
      final group = row.readTable(_database.syncedGroups);
      final member = row.readTable(_database.syncedGroupMembers);
      byGroup
          .putIfAbsent(group.id, () => (group.name, []))
          .$2
          .add(
            GroupMember(
              userId: member.userId,
              displayName: row.readTable(_database.syncedProfiles).displayName,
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
