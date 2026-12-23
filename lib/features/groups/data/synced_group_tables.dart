import 'package:drift/drift.dart';
import 'package:nest/sync/local_table_spec.dart';

/// 서버에서 동기화되는 그룹 정보. 내가 속한 그룹만 내려온다. 앱은 읽기만 하고
/// 변경은 온라인 RPC 로 한다.
@DataClassName('SyncedGroupRow')
class SyncedGroups extends Table {
  @override
  String get tableName => 'groups';

  TextColumn get id => text()();
  TextColumn get name => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SyncedGroupMemberRow')
class SyncedGroupMembers extends Table {
  @override
  String get tableName => 'group_members';

  TextColumn get id => text()();
  TextColumn get groupId => text()();
  TextColumn get userId => text()();
  TextColumn get role => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 같은 그룹 구성원의 이름.
@DataClassName('SyncedProfileRow')
class SyncedProfiles extends Table {
  @override
  String get tableName => 'profiles';

  TextColumn get id => text()();
  TextColumn get displayName => text()();

  @override
  Set<Column> get primaryKey => {id};
}

const syncedGroupsSpec = LocalTableSpec(
  name: 'groups',
  columns: {'name': LocalColumnType.text},
  localOnly: false,
);

const syncedGroupMembersSpec = LocalTableSpec(
  name: 'group_members',
  columns: {
    'group_id': LocalColumnType.text,
    'user_id': LocalColumnType.text,
    'role': LocalColumnType.text,
  },
  localOnly: false,
);

const syncedProfilesSpec = LocalTableSpec(
  name: 'profiles',
  columns: {'display_name': LocalColumnType.text},
  localOnly: false,
);
