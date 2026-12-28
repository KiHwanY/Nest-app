import 'package:drift/drift.dart';
import 'package:nest/sync/local_table_spec.dart';

/// 이 휴대폰의 항목을 어느 그룹에 어떤 id 로 복사했는지. 지우면 다시 가져올 때
/// 같은 항목이 두 번 들어간다.
@DataClassName('ShoppingCopyRow')
class LocalShoppingCopies extends Table {
  @override
  String get tableName => 'local_shopping_copies';

  /// 원본 id 와 그룹 id 의 조합.
  TextColumn get id => text()();
  TextColumn get itemId => text()();
  TextColumn get groupId => text()();
  TextColumn get newId => text()();

  @override
  Set<Column> get primaryKey => {id};
}

const localShoppingCopiesSpec = LocalTableSpec(
  name: 'local_shopping_copies',
  columns: {
    'item_id': LocalColumnType.text,
    'group_id': LocalColumnType.text,
    'new_id': LocalColumnType.text,
  },
  localOnly: true,
);

/// 가져오기 안내를 접은 그룹. id 는 그룹 id 다.
@DataClassName('DismissedImportRow')
class DismissedImports extends Table {
  @override
  String get tableName => 'cache_dismissed_imports';

  TextColumn get id => text()();
  DateTimeColumn get dismissedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

const dismissedImportsSpec = LocalTableSpec(
  name: 'cache_dismissed_imports',
  columns: {'dismissed_at': LocalColumnType.text},
  localOnly: true,
);
