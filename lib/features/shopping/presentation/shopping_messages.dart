import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/presentation/shopping_list_notifier.dart';

extension ShoppingInputErrorMessage on ShoppingInputError {
  String get message => switch (this) {
    ShoppingInputError.emptyName => '이름을 입력하세요',
    ShoppingInputError.nameTooLong =>
      '이름은 ${ShoppingItemInput.maxNameLength}자까지 쓸 수 있어요',
    ShoppingInputError.quantityTooLong =>
      '수량은 ${ShoppingItemInput.maxQuantityLength}자까지 쓸 수 있어요',
  };
}

extension ShoppingCommandResultMessage on ShoppingCommandResult {
  /// 성공이면 null.
  String? get errorMessage => switch (this) {
    ShoppingCommandResult.success => null,
    ShoppingCommandResult.notFound => '이미 삭제된 항목이에요',
    ShoppingCommandResult.listGone => '이 그룹을 더 볼 수 없어 저장하지 않았어요',
    ShoppingCommandResult.failed => '저장하지 못했어요',
  };
}
