import 'package:freezed_annotation/freezed_annotation.dart';

part 'shopping_item.freezed.dart';

@freezed
abstract class ShoppingItem with _$ShoppingItem {
  const factory({
    required String id,
    required String name,
    required DateTime updatedAt,
    String? quantity,
    DateTime? checkedAt,

    /// 이 휴대폰 목록의 항목에는 없다.
    String? assigneeId,
  }) = _ShoppingItem;

  const new _();

  bool get isChecked => checkedAt != null;
}
