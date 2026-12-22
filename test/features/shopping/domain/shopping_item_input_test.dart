import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';

void main() {
  final cases = <(String, String?, ShoppingInputError?)>[
    ('', null, ShoppingInputError.emptyName),
    ('   ', null, ShoppingInputError.emptyName),
    ('가' * 100, null, null),
    ('가' * 101, null, ShoppingInputError.nameTooLong),
    ('👨‍👩‍👧' * 100, null, null),
    ('우유', '1' * 20, null),
    ('우유', '1' * 21, ShoppingInputError.quantityTooLong),
  ];

  for (final (name, quantity, expected) in cases) {
    test('이름 ${name.length}자, 수량 ${quantity?.length} → $expected', () {
      expect(
        ShoppingItemInput.validate(name: name, quantity: quantity),
        expected,
      );
      if (expected != null) {
        expect(
          () => ShoppingItemInput.parse(name: name, quantity: quantity),
          throwsArgumentError,
        );
      }
    });
  }

  test('앞뒤 공백을 지우고 빈 수량은 null 로 만든다', () {
    final input = ShoppingItemInput.parse(name: ' 우유 ', quantity: ' ');

    expect(input.name, '우유');
    expect(input.quantity, isNull);
  });
}
