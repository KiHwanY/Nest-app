import 'package:drift/drift.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/features/shopping/data/drift_item_repository.dart';
import 'package:nest/features/shopping/data/shopping_items_table.dart';
import 'package:nest/features/shopping/domain/group_shopping_repository.dart';

final class DriftGroupShoppingRepository
    extends DriftItemRepository<$ShoppingItemsTable>
    implements GroupShoppingRepository {
  const new(
    super.database,
    super._idGenerator,
    super._clock, {
    required this.groupId,
  });

  final String groupId;

  @override
  TableInfo<$ShoppingItemsTable, ShoppingItemRow> get table =>
      database.shoppingItems;

  @override
  Expression<bool> isInList($ShoppingItemsTable t) => t.groupId.equals(groupId);

  @override
  Map<String, Expression> get listValues => {'group_id': Variable(groupId)};

  @override
  Future<void> ensureWritable() async {
    // 세션을 끝내는 중이다. 이제 쓰면 보내지 못하고 지워질 수 있다.
    if ((await database.sync.watchState().first).isSuspended) {
      throw const ShoppingListGoneException();
    }
    final query = database.select(database.syncedGroups)
      ..where((t) => t.id.equals(groupId));
    if (await query.getSingleOrNull() == null) {
      throw const ShoppingListGoneException();
    }
  }

  @override
  Map<String, Expression> assigneeValues(ShoppingItemRow row, String? userId) =>
      {if (row.assigneeId != userId) 'assignee_id': Variable(userId)};

  @override
  Future<void> setAssignee(String id, String? userId) => write(() async {
    final values = assigneeValues(await findLive(id), userId);
    if (values.isNotEmpty) await update(id, values);
  });
}
