import 'package:drift/drift.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/core/time/clock.dart';
import 'package:nest/features/shopping/data/drift_item_repository.dart';
import 'package:nest/features/shopping/data/shopping_items_table.dart';
import 'package:nest/features/shopping/domain/shopping_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'drift_shopping_repository.g.dart';

/// 이 휴대폰에만 있는 목록.
final class DriftShoppingRepository
    extends DriftItemRepository<$LocalShoppingItemsTable> {
  const new(super.database, super._idGenerator, super._clock);

  @override
  TableInfo<$LocalShoppingItemsTable, ShoppingItemRow> get table =>
      database.localShoppingItems;
}

@Riverpod(keepAlive: true, retry: noRetry)
Future<ShoppingRepository> shoppingRepository(Ref ref) async {
  final idGenerator = ref.watch(idGeneratorProvider);
  final clock = ref.watch(clockProvider);
  final database = await ref.watch(appDatabaseProvider.future);
  return DriftShoppingRepository(database, idGenerator, clock);
}
