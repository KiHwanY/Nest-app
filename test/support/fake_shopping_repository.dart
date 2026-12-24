import 'dart:async';

import 'package:nest/features/shopping/domain/group_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/domain/shopping_repository.dart';

/// 메모리에만 저장하는 Repository. 실제 DB 처럼 쓰기 결과를 스트림으로 알린다.
final class FakeShoppingRepository implements GroupShoppingRepository {
  new({List<ShoppingItem> items = const [], this.emitDelay = Duration.zero})
    : _items = [...items];

  static final DateTime _time = DateTime.utc(2026, 12, 22, 9);

  final Duration emitDelay;
  final List<ShoppingItem> _items;
  final Set<String> _deleted = {};
  final StreamController<void> _changes = StreamController.broadcast();
  int _sequence = 0;
  int addCalls = 0;

  /// null 이 아니면 구독이 이 오류로 실패한다.
  Object? watchError;

  /// null 이 아니면 모든 쓰기가 이 오류로 실패한다.
  Object? writeError;

  /// true 이면 첫 값을 내보내지 않는다.
  bool neverEmits = false;

  List<ShoppingItem> get visible {
    final live = _items.where((item) => !_deleted.contains(item.id)).toList();
    return [
      ...live.where((item) => !item.isChecked),
      ...live.where((item) => item.isChecked),
    ];
  }

  @override
  Stream<List<ShoppingItem>> watchItems() async* {
    if (watchError case final error?) {
      Error.throwWithStackTrace(error, StackTrace.current);
    }
    if (neverEmits) await Completer<void>().future;
    yield visible;
    await for (final _ in _changes.stream) {
      await Future<void>.delayed(emitDelay);
      yield visible;
    }
  }

  @override
  Future<String> add(ShoppingItemInput input) async {
    addCalls++;
    _failIfNeeded();
    final id = 'new-${_sequence++}';
    _items.insert(
      0,
      ShoppingItem(
        id: id,
        name: input.name,
        quantity: input.quantity,
        updatedAt: _time,
      ),
    );
    _changes.add(null);
    return id;
  }

  @override
  Future<void> edit(
    String id,
    ShoppingItemInput input, {
    ShoppingItem? base,
    AssigneeChange? assignee,
  }) async {
    _replace(
      id,
      (item) => item.copyWith(
        name: input.name == base?.name ? item.name : input.name,
        quantity: base != null && input.quantity == base.quantity
            ? item.quantity
            : input.quantity,
        assigneeId: assignee == null ? item.assigneeId : assignee.userId,
      ),
    );
    if (assignee != null) assigned.add((id, assignee.userId));
  }

  @override
  Future<void> setChecked(String id, {required bool checked}) async =>
      _replace(id, (item) => item.copyWith(checkedAt: checked ? _time : null));

  /// 담당자를 바꾼 호출. (항목 id, 사용자 id)
  final List<(String, String?)> assigned = [];

  @override
  Future<void> setAssignee(String id, String? userId) async {
    _replace(id, (item) => item.copyWith(assigneeId: userId));
    assigned.add((id, userId));
  }

  @override
  Future<void> softDelete(Set<String> ids) async {
    _failIfNeeded();
    _deleted.addAll(ids);
    _changes.add(null);
  }

  @override
  Future<void> restore(Set<String> ids) async {
    _failIfNeeded();
    _deleted.removeAll(ids);
    _changes.add(null);
  }

  void _replace(String id, ShoppingItem Function(ShoppingItem) change) {
    _failIfNeeded();
    final index = _items.indexWhere((item) => item.id == id);
    if (index < 0 || _deleted.contains(id)) {
      throw const ShoppingItemNotFoundException();
    }
    _items[index] = change(_items[index]);
    _changes.add(null);
  }

  void _failIfNeeded() {
    if (writeError case final error?) {
      Error.throwWithStackTrace(error, StackTrace.current);
    }
  }
}
