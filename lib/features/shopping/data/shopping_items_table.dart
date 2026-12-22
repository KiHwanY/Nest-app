import 'package:drift/drift.dart';
import 'package:nest/sync/local_table_spec.dart';

/// 엔진이 뷰로 만들기 때문에 SQL 기본값과 NOT NULL 이 동작하지 않는다.
/// `withDefault` 를 쓰지 말고 Repository 가 모든 값을 채운다.
@DataClassName('ShoppingItemRow')
class ShoppingItems extends Table {
  @override
  String get tableName => 'local_shopping_items';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get quantity => text().nullable()();
  DateTimeColumn get checkedAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// 주의: 이 정의를 제거하거나 `localOnly` 를 false 로 바꾸면 사용자의 장보기
/// 데이터가 영구 삭제된다. 3단계에서는 새 테이블로 복사한다.
/// (docs/stages/stage-1.md 결정 1)
const shoppingItemsSpec = LocalTableSpec(
  name: 'local_shopping_items',
  columns: {
    'name': LocalColumnType.text,
    'quantity': LocalColumnType.text,
    'checked_at': LocalColumnType.text,
    'updated_at': LocalColumnType.text,
    'deleted_at': LocalColumnType.text,
  },
  localOnly: true,
);
