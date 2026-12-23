import 'package:drift/drift.dart';
import 'package:nest/sync/local_table_spec.dart';

/// 이 휴대폰 목록과 그룹 목록이 함께 쓰는 컬럼.
///
/// 엔진이 뷰로 만들기 때문에 SQL 기본값과 NOT NULL 이 동작하지 않는다.
/// `withDefault` 를 쓰지 말고 Repository 가 모든 값을 채운다.
mixin ShoppingItemColumns on Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get quantity => text().nullable()();
  DateTimeColumn get checkedAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

final class ShoppingItemRow {
  const new({
    required this.id,
    required this.name,
    required this.quantity,
    required this.checkedAt,
    required this.updatedAt,
    required this.deletedAt,
    this.groupId,
    this.assigneeId,
  });

  final String id;
  final String name;
  final String? quantity;
  final DateTime? checkedAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  /// 이 휴대폰 목록이면 null.
  final String? groupId;
  final String? assigneeId;
}

/// 이 휴대폰에만 있는 목록.
@UseRowClass(ShoppingItemRow)
class LocalShoppingItems extends Table with ShoppingItemColumns {
  @override
  String get tableName => 'local_shopping_items';
}

/// 그룹 구성원과 공유하는 목록. 서버의 `shopping_items` 와 같다.
@UseRowClass(ShoppingItemRow)
class ShoppingItems extends Table with ShoppingItemColumns {
  @override
  String get tableName => 'shopping_items';

  TextColumn get groupId => text()();
  TextColumn get assigneeId => text().nullable()();
}

/// 주의: 이 정의를 제거하거나 `localOnly` 를 false 로 바꾸면 사용자의 장보기
/// 데이터가 영구 삭제된다. 그룹 목록은 별도 테이블이다.
/// (docs/stages/stage-1.md 결정 1)
const localShoppingItemsSpec = LocalTableSpec(
  name: 'local_shopping_items',
  columns: _itemColumns,
  localOnly: true,
);

const shoppingItemsSpec = LocalTableSpec(
  name: 'shopping_items',
  columns: {
    ..._itemColumns,
    'group_id': LocalColumnType.text,
    'assignee_id': LocalColumnType.text,
  },
  localOnly: false,
  uploadFunction: 'apply_shopping_changes',
  // 완료로 알고 지웠는지 서버가 판단하는 데 쓴다.
  trackedPrevious: ['checked_at'],
);

const Map<String, LocalColumnType> _itemColumns = {
  'name': LocalColumnType.text,
  'quantity': LocalColumnType.text,
  'checked_at': LocalColumnType.text,
  'updated_at': LocalColumnType.text,
  'deleted_at': LocalColumnType.text,
};
