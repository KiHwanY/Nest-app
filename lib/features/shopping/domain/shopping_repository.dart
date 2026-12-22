import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';

abstract interface class ShoppingRepository {
  /// 삭제되지 않은 항목. 미완료(최근 추가 순), 완료(최근 완료 순)로 정렬된다.
  Stream<List<ShoppingItem>> watchItems();

  /// 새 항목의 id 를 돌려준다.
  Future<String> add(ShoppingItemInput input);

  /// 없거나 삭제된 항목이면 [ShoppingItemNotFoundException].
  Future<void> edit(String id, ShoppingItemInput input);

  /// 없거나 삭제된 항목이면 [ShoppingItemNotFoundException].
  Future<void> setChecked(String id, {required bool checked});

  Future<void> softDelete(Set<String> ids);

  Future<void> restore(Set<String> ids);
}

final class ShoppingItemNotFoundException implements Exception {
  const new();
}
