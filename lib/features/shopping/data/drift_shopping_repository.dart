import 'package:drift/drift.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/core/time/clock.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/domain/shopping_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'drift_shopping_repository.g.dart';

final class DriftShoppingRepository implements ShoppingRepository {
  const new(this._database, this._idGenerator, this._clock);

  final AppDatabase _database;
  final IdGenerator _idGenerator;
  final Clock _clock;

  @override
  Stream<List<ShoppingItem>> watchItems() {
    final query = _database.select(_database.shoppingItems)
      ..where(
        (t) =>
            t.deletedAt.isNull() &
            // 엔진은 NOT NULL 을 강제하지 않는다. 필수값이 빠진 행 하나가 목록
            // 전체를 오류로 만들지 않도록 제외한다.
            t.name.isNotNull() &
            t.updatedAt.isNotNull(),
      )
      ..orderBy([
        (t) => OrderingTerm.asc(t.checkedAt.isNotNull()),
        (t) => OrderingTerm.desc(t.checkedAt),
        (t) => OrderingTerm.desc(t.id),
      ]);
    return query.watch().map((rows) => rows.map(_toItem).toList());
  }

  @override
  Future<String> add(ShoppingItemInput input) async {
    final id = _idGenerator.newId();
    await _database
        .into(_database.shoppingItems)
        .insert(
          ShoppingItemsCompanion.insert(
            id: id,
            name: input.name,
            quantity: Value(input.quantity),
            updatedAt: _clock.nowUtc(),
          ),
        );
    return id;
  }

  @override
  Future<void> edit(String id, ShoppingItemInput input) {
    return _database.transaction(() async {
      final row = await _findLive(id);
      if (row.name == input.name && row.quantity == input.quantity) return;
      await _write(
        id,
        ShoppingItemsCompanion(
          name: Value(input.name),
          quantity: Value(input.quantity),
          updatedAt: Value(_clock.nowUtc()),
        ),
      );
    });
  }

  @override
  Future<void> setChecked(String id, {required bool checked}) {
    return _database.transaction(() async {
      final row = await _findLive(id);
      if ((row.checkedAt != null) == checked) return;
      final now = _clock.nowUtc();
      await _write(
        id,
        ShoppingItemsCompanion(
          checkedAt: Value(checked ? now : null),
          updatedAt: Value(now),
        ),
      );
    });
  }

  @override
  Future<void> softDelete(Set<String> ids) => _setDeleted(ids, deleted: true);

  @override
  Future<void> restore(Set<String> ids) => _setDeleted(ids, deleted: false);

  /// 이미 원하는 상태인 행은 조건에서 빠지므로 `updatedAt` 이 바뀌지 않는다.
  Future<void> _setDeleted(Set<String> ids, {required bool deleted}) async {
    final now = _clock.nowUtc();
    final statement = _database.update(_database.shoppingItems)
      ..where(
        (t) =>
            t.id.isIn(ids) &
            (deleted ? t.deletedAt.isNull() : t.deletedAt.isNotNull()),
      );
    await statement.write(
      ShoppingItemsCompanion(
        deletedAt: Value(deleted ? now : null),
        updatedAt: Value(now),
      ),
    );
  }

  /// 엔진의 뷰는 갱신된 행 수를 항상 0 으로 알려주므로 존재 여부를 먼저 조회한다.
  Future<ShoppingItemRow> _findLive(String id) async {
    final query = _database.select(_database.shoppingItems)
      ..where((t) => t.id.equals(id) & t.deletedAt.isNull());
    final row = await query.getSingleOrNull();
    if (row == null) throw const ShoppingItemNotFoundException();
    return row;
  }

  Future<void> _write(String id, ShoppingItemsCompanion values) async {
    final statement = _database.update(_database.shoppingItems)
      ..where((t) => t.id.equals(id));
    await statement.write(values);
  }

  ShoppingItem _toItem(ShoppingItemRow row) => ShoppingItem(
    id: row.id,
    name: row.name,
    quantity: row.quantity,
    checkedAt: row.checkedAt,
    updatedAt: row.updatedAt,
  );
}

@Riverpod(keepAlive: true, retry: noRetry)
Future<ShoppingRepository> shoppingRepository(Ref ref) async {
  final idGenerator = ref.watch(idGeneratorProvider);
  final clock = ref.watch(clockProvider);
  final database = await ref.watch(appDatabaseProvider.future);
  return DriftShoppingRepository(database, idGenerator, clock);
}
