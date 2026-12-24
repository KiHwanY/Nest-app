import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/presentation/shopping_list_notifier.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_engine.dart';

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

extension SyncRejectionMessage on SyncRejection {
  String get itemName => switch (data['name']) {
    final String name when name.isNotEmpty => name,
    _ => '이름을 알 수 없는 항목',
  };

  String get message => switch ((kind, reason)) {
    (_, 'not_allowed') => '그룹을 더 볼 수 없어 저장되지 않았어요',
    (_, 'limit_reached') => '그룹의 항목이 너무 많아 저장되지 않았어요',
    (MutationKind.put, _) => '추가하지 못했어요',
    (MutationKind.patch, _) => '바꾸지 못했어요',
  };
}
