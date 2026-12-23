import 'package:nest/features/shopping/domain/shopping_repository.dart';

/// 그룹 구성원과 공유하는 목록. 쓰기는 이 기기에 먼저 저장되고 나중에 올라간다.
///
/// 그룹이 더는 내 것이 아니면 모든 쓰기가 [ShoppingListGoneException] 을
/// 던지고 아무것도 저장하지 않는다.
abstract interface class GroupShoppingRepository implements ShoppingRepository {
  /// [userId] 가 null 이면 담당자를 비운다.
  Future<void> setAssignee(String id, String? userId);
}

/// 그룹에서 나갔거나, 내보내졌거나, 그룹이 삭제됐다.
final class ShoppingListGoneException implements Exception {
  const new();
}
