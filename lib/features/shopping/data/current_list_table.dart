import 'package:drift/drift.dart';
import 'package:nest/sync/local_table_spec.dart';

/// 계정마다 마지막에 고른 목록. 로그아웃하면 다른 `cache_*` 와 함께 지워진다.
@DataClassName('CurrentListRow')
class CurrentLists extends Table {
  @override
  String get tableName => 'cache_current_list';

  /// 계정 id.
  TextColumn get id => text()();

  /// 이 휴대폰 목록이면 null.
  TextColumn get groupId => text().nullable()();

  /// 고른 것이 아니라 보던 그룹이 사라져서 바뀌었다.
  BoolColumn get isLost => boolean()();

  @override
  Set<Column> get primaryKey => {id};
}

const currentListsSpec = LocalTableSpec(
  name: 'cache_current_list',
  columns: {
    'group_id': LocalColumnType.text,
    'is_lost': LocalColumnType.integer,
  },
  localOnly: true,
);
