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

  /// 서버가 받는 한도. 눈에 보이는 글자 하나가 코드 포인트 수십 개일 수 있어
  /// 따로 센다. 넘으면 저장은 되지만 그룹에 올라가지 못한다.
  static const int _maxNameRunes = 1000;
  static const int _maxQuantityRunes = 200;

  final String name;
  final String? quantity;

  /// 글자 수는 `TextField.maxLength` 와 같이 눈에 보이는 글자 단위로 센다.
  static ShoppingInputError? validate({
    required String name,
    String? quantity,
  }) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return ShoppingInputError.emptyName;
    if (trimmedName.characters.length > maxNameLength ||
        trimmedName.runes.length > _maxNameRunes) {
      return ShoppingInputError.nameTooLong;
    }
    final trimmedQuantity = quantity?.trim() ?? '';
    if (trimmedQuantity.characters.length > maxQuantityLength ||
        trimmedQuantity.runes.length > _maxQuantityRunes) {
      return ShoppingInputError.quantityTooLong;
    }
    return null;
  }
}
