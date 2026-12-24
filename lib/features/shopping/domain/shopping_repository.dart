import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';

/// `userId` 가 null 이면 담당자를 비운다.
typedef AssigneeChange = ({String? userId});

abstract interface class ShoppingRepository {
  /// 삭제되지 않은 항목. 미완료(최근 추가 순), 완료(최근 완료 순)로 정렬된다.
  Stream<List<ShoppingItem>> watchItems();

  /// 새 항목의 id 를 돌려준다.
  Future<String> add(ShoppingItemInput input);

  /// 없거나 삭제된 항목이면 [ShoppingItemNotFoundException].
  ///
  /// [base] 는 사용자가 고치기 시작할 때 본 값이다. 주면 거기서 달라진 것만
  /// 써서, 그사이 다른 사람이 바꾼 값을 덮지 않는다. [assignee] 는 담당자를
  /// 바꿨을 때만 준다. 담당자가 없는 목록은 무시한다.
  Future<void> edit(
    String id,
    ShoppingItemInput input, {
    ShoppingItem? base,
    AssigneeChange? assignee,
  });

  /// 없거나 삭제된 항목이면 [ShoppingItemNotFoundException].
  Future<void> setChecked(String id, {required bool checked});

  Future<void> softDelete(Set<String> ids);

  Future<void> restore(Set<String> ids);
}

final class ShoppingItemNotFoundException implements Exception {
  const new();
}
