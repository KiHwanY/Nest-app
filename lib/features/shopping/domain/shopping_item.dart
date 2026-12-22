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
  }) = _ShoppingItem;

  const new _();

  bool get isChecked => checkedAt != null;
}
