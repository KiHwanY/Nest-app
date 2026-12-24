import 'package:nest/features/shopping/domain/shopping_item_input.dart';

/// 이 휴대폰 목록을 그룹 목록으로 복사한다. 사용자가 확인했을 때만 부른다.
/// 원본은 바꾸지 않으며, 여러 번 불러도 같은 항목이 두 번 들어가지 않는다.
abstract interface class DeviceListImporter {
  /// 아직 그룹에 없는 항목 수.
  Stream<int> watchImportable(String groupId);

  /// 새로 넣은 수. 그룹을 더 볼 수 없으면 `ShoppingListGoneException`.
  Future<int> importTo(String groupId);

  /// 서버가 받지 않은 추가를 이 휴대폰 목록에 담는다. 가져왔던 항목이고 내용이
  /// 같은 원본이 아직 있으면 두 개가 되지 않도록 아무것도 하지 않는다.
  Future<void> keepRejected(String recordId, ShoppingItemInput item);

  /// 가져오겠느냐는 안내를 접었는지. 접어도 가져올 수는 있다.
  Stream<bool> watchDismissed(String groupId);

  Future<void> dismiss(String groupId);
}
