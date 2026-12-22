import 'package:characters/characters.dart';

enum ShoppingInputError { emptyName, nameTooLong, quantityTooLong }

/// 검증을 통과한 입력값. 앞뒤 공백은 제거되고 빈 수량은 null 이 된다.
final class ShoppingItemInput {
  factory parse({required String name, String? quantity}) {
    final error = validate(name: name, quantity: quantity);
    if (error != null) throw ArgumentError(error.name);
    final trimmedQuantity = quantity?.trim() ?? '';
    return ShoppingItemInput._(
      name: name.trim(),
      quantity: trimmedQuantity.isEmpty ? null : trimmedQuantity,
    );
  }

  const new _({required this.name, required this.quantity});

  static const int maxNameLength = 100;
  static const int maxQuantityLength = 20;

  final String name;
  final String? quantity;

  /// 글자 수는 `TextField.maxLength` 와 같이 눈에 보이는 글자 단위로 센다.
  static ShoppingInputError? validate({
    required String name,
    String? quantity,
  }) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return ShoppingInputError.emptyName;
    if (trimmedName.characters.length > maxNameLength) {
      return ShoppingInputError.nameTooLong;
    }
    if ((quantity?.trim() ?? '').characters.length > maxQuantityLength) {
      return ShoppingInputError.quantityTooLong;
    }
    return null;
  }
}
