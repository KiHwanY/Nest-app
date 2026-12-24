import 'package:drift/drift.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/core/time/clock.dart';
import 'package:nest/features/shopping/data/drift_group_shopping_repository.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/data/shopping_items_table.dart';
import 'package:nest/features/shopping/domain/device_list_importer.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'drift_device_list_importer.g.dart';

final class DriftDeviceListImporter implements DeviceListImporter {
  const new(this._database, this._idGenerator, this._clock);

  final AppDatabase _database;
  final IdGenerator _idGenerator;
  final Clock _clock;

  /// 그룹에서 지운 항목은 삭제 표시된 행이 남아 있어 다시 가져오지 않는다.
  @override
  Stream<int> watchImportable(String groupId) =>
      _missing(groupId).watch().map((rows) => rows.length).distinct();

  /// 그룹에 대응하는 행이 없는 항목과, 전에 정한 새 id. 만든 순서대로다.
  JoinedSelectStatement<HasResultSet, dynamic> _missing(String groupId) {
    final items = _database.localShoppingItems;
    final copies = _database.localShoppingCopies;
    final shared = _database.shoppingItems;
    return _database.select(items).join([
        leftOuterJoin(
          copies,
          copies.itemId.equalsExp(items.id) & copies.groupId.equals(groupId),
        ),
        leftOuterJoin(shared, shared.id.equalsExp(copies.newId)),
      ])
      ..where(
        items.deletedAt.isNull() &
            items.name.isNotNull() &
            items.updatedAt.isNotNull() &
            shared.id.isNull(),
      )
      ..orderBy([OrderingTerm.asc(items.id)]);
  }

  @override
  Future<int> importTo(String groupId) {
    final group = DriftGroupShoppingRepository(
      _database,
      _idGenerator,
      _clock,
      groupId: groupId,
    );
    return group.write(() async {
      final rows = await _missing(groupId).get();
      final now = _clock.nowUtc();
      for (final row in rows) {
        final item = row.readTable(_database.localShoppingItems);
        final copy = row.readTableOrNull(_database.localShoppingCopies);
        final newId = copy?.newId ?? await _remember(item, groupId);
        await _database
            .into(_database.shoppingItems)
            .insert(
              RawValuesInsertable({
                'id': Variable(newId),
                'group_id': Variable(groupId),
                'name': Variable(item.name),
                'quantity': Variable(item.quantity),
                'checked_at': Variable(item.checkedAt),
                'updated_at': Variable(now),
              }),
            );
      }
      return rows.length;
    });
  }

  Future<String> _remember(ShoppingItemRow item, String groupId) async {
    final newId = _idGenerator.newId();
    await _database
        .into(_database.localShoppingCopies)
        .insert(
          LocalShoppingCopiesCompanion.insert(
            id: '${item.id}/$groupId',
            itemId: item.id,
            groupId: groupId,
            newId: newId,
          ),
        );
    return newId;
  }

  @override
  Future<void> keepRejected(
    String recordId,
    ShoppingItemInput item,
  ) => _database.transaction(() async {
    final items = _database.localShoppingItems;
    final copies = _database.localShoppingCopies;
    final original = _database.select(items).join([
      innerJoin(copies, copies.itemId.equalsExp(items.id)),
    ])..where(copies.newId.equals(recordId) & items.deletedAt.isNull());
    final isStillThere = (await original.get())
        .map((row) => row.readTable(items))
        .any((row) => row.name == item.name && row.quantity == item.quantity);
    if (isStillThere) return;
    await DriftShoppingRepository(_database, _idGenerator, _clock).add(item);
  });

  @override
  Stream<bool> watchDismissed(String groupId) =>
      (_database.select(_database.dismissedImports)
            ..where((t) => t.id.equals(groupId)))
          .watch()
          .map((rows) => rows.isNotEmpty)
          .distinct();

  @override
  Future<void> dismiss(String groupId) => _database.transaction(() async {
    final table = _database.dismissedImports;
    await (_database.delete(table)..where((t) => t.id.equals(groupId))).go();
    await _database
        .into(table)
        .insert(
          DismissedImportsCompanion.insert(
            id: groupId,
            dismissedAt: _clock.nowUtc(),
          ),
        );
  });
}

@Riverpod(keepAlive: true, retry: noRetry)
Future<DeviceListImporter> deviceListImporter(Ref ref) async =>
    DriftDeviceListImporter(
      await ref.watch(appDatabaseProvider.future),
      ref.watch(idGeneratorProvider),
      ref.watch(clockProvider),
    );
