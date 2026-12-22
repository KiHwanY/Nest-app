import 'package:drift/drift.dart';
import 'package:nest/sync/local_table_spec.dart';

/// 서버 그룹의 사본. `cache_*` 는 사용자 원본이 아니므로 언제 지워도 된다.
@DataClassName('CachedGroupRow')
class CachedGroups extends Table {
  @override
  String get tableName => 'cache_groups';

  TextColumn get id => text()();

  /// 이 사본을 받은 계정.
  TextColumn get accountId => text()();
  TextColumn get name => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CachedGroupMemberRow')
class CachedGroupMembers extends Table {
  @override
  String get tableName => 'cache_group_members';

  TextColumn get id => text()();
  TextColumn get accountId => text()();
  TextColumn get groupId => text()();
  TextColumn get userId => text()();
  TextColumn get displayName => text()();
  TextColumn get role => text()();

  @override
  Set<Column> get primaryKey => {id};
}

const cachedGroupsSpec = LocalTableSpec(
  name: 'cache_groups',
  columns: {'account_id': LocalColumnType.text, 'name': LocalColumnType.text},
  localOnly: true,
);

const cachedGroupMembersSpec = LocalTableSpec(
  name: 'cache_group_members',
  columns: {
    'account_id': LocalColumnType.text,
    'group_id': LocalColumnType.text,
    'user_id': LocalColumnType.text,
    'display_name': LocalColumnType.text,
    'role': LocalColumnType.text,
  },
  localOnly: true,
);
