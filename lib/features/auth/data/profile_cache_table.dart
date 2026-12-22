import 'package:drift/drift.dart';
import 'package:nest/sync/local_table_spec.dart';

/// 서버 프로필의 사본. `cache_*` 는 사용자 원본이 아니므로 언제 지워도 된다.
@DataClassName('CachedProfileRow')
class CachedProfiles extends Table {
  @override
  String get tableName => 'cache_profiles';

  TextColumn get id => text()();
  TextColumn get displayName => text()();

  @override
  Set<Column> get primaryKey => {id};
}

const cachedProfilesSpec = LocalTableSpec(
  name: 'cache_profiles',
  columns: {'display_name': LocalColumnType.text},
  localOnly: true,
);
