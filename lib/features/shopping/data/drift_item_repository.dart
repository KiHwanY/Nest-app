import 'package:drift/drift.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/core/time/clock.dart';
import 'package:nest/features/shopping/data/shopping_items_table.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/domain/shopping_repository.dart';

/// 어느 목록이든 같은 규칙. 하위 클래스는 테이블과 범위만 정한다.
abstract base class DriftItemRepository<T extends ShoppingItemColumns>
    implements ShoppingRepository {
  const new(this.database, this._idGenerator, this._clock);

  final AppDatabase database;
  final IdGenerator _idGenerator;
  final Clock _clock;

  TableInfo<T, ShoppingItemRow> get table;

  /// 이 목록에 속한 행만 고르는 조건.
  Expression<bool> isInList(T t) => const Constant(true);

  /// 새 행에 더 넣을 값.
  Map<String, Expression> get listValues => const {};

  /// 담당자를 [userId] 로 바꿀 때 쓸 값. 바뀌지 않으면 비어 있다.
  Map<String, Expression> assigneeValues(ShoppingItemRow row, String? userId) =>
      const {};

  /// 쓰기와 같은 트랜잭션에서 부른다. 쓸 수 없는 목록이면 던진다.
  Future<void> ensureWritable() async {}

  @override
  Stream<List<ShoppingItem>> watchItems() {
    final query = database.select(table)
      ..where(
        (t) =>
            isInList(t) &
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
  Future<String> add(ShoppingItemInput input) => write(() async {
    final id = _idGenerator.newId();
    await database
        .into(table)
        .insert(
          RawValuesInsertable({
            'id': Variable(id),
            'name': Variable(input.name),
            'quantity': Variable(input.quantity),
            'updated_at': Variable(_clock.nowUtc()),
            ...listValues,
          }),
        );
    return id;
  });

  @override
  Future<void> edit(
    String id,
    ShoppingItemInput input, {
    ShoppingItem? base,
    AssigneeChange? assignee,
  }) => write(() async {
    final row = await findLive(id);
    final values = {
      if (input.name != row.name && input.name != base?.name)
        'name': Variable(input.name),
      if (input.quantity != row.quantity &&
          (base == null || input.quantity != base.quantity))
        'quantity': Variable(input.quantity),
      if (assignee != null) ...assigneeValues(row, assignee.userId),
    };
    if (values.isNotEmpty) await update(id, values);
  });

  @override
  Future<void> setChecked(String id, {required bool checked}) =>
      write(() async {
        final row = await findLive(id);
        if ((row.checkedAt != null) == checked) return;
        final now = _clock.nowUtc();
        await update(id, {'checked_at': Variable(checked ? now : null)}, now);
      });

  @override
  Future<void> softDelete(Set<String> ids) => _setDeleted(ids, deleted: true);

  @override
  Future<void> restore(Set<String> ids) => _setDeleted(ids, deleted: false);

  /// 이미 원하는 상태인 행은 조건에서 빠지므로 `updatedAt` 이 바뀌지 않는다.
  Future<void> _setDeleted(Set<String> ids, {required bool deleted}) =>
      write(() async {
        final now = _clock.nowUtc();
        final statement = database.update(table)
          ..where(
            (t) =>
                isInList(t) &
                t.id.isIn(ids) &
                (deleted ? t.deletedAt.isNull() : t.deletedAt.isNotNull()),
          );
        await statement.write(
          RawValuesInsertable({
            'deleted_at': Variable(deleted ? now : null),
            'updated_at': Variable(now),
          }),
        );
      });

  /// 목록이 아직 있는지 확인하고 [action] 을 한 트랜잭션으로 실행한다.
  Future<R> write<R>(Future<R> Function() action) =>
      database.transaction(() async {
        await ensureWritable();
        return await action();
      });

  /// 엔진의 뷰는 갱신된 행 수를 항상 0 으로 알려주므로 존재 여부를 먼저 조회한다.
  Future<ShoppingItemRow> findLive(String id) async {
    final query = database.select(table)
      ..where((t) => isInList(t) & t.id.equals(id) & t.deletedAt.isNull());
    final row = await query.getSingleOrNull();
    if (row == null) throw const ShoppingItemNotFoundException();
    return row;
  }

  Future<void> update(
    String id,
    Map<String, Expression> values, [
    DateTime? now,
  ]) async {
    final statement = database.update(table)..where((t) => t.id.equals(id));
    await statement.write(
      RawValuesInsertable({
        ...values,
        'updated_at': Variable(now ?? _clock.nowUtc()),
      }),
    );
  }

  ShoppingItem _toItem(ShoppingItemRow row) => ShoppingItem(
    id: row.id,
    name: row.name,
    quantity: row.quantity,
    checkedAt: row.checkedAt,
    updatedAt: row.updatedAt,
    assigneeId: row.assigneeId,
  );
}
