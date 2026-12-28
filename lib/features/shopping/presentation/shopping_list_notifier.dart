import 'dart:developer' as developer;

import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/db/database_path.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/group_shopping_repository.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/domain/shopping_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'shopping_list_notifier.g.dart';

enum ShoppingCommandResult { success, notFound, listGone, failed }

/// 상태는 로컬 DB 의 변경 스트림으로만 바뀐다. 명령의 결과를 상태에 직접
/// 넣지 않는다.
@Riverpod(retry: noRetry)
class ShoppingListNotifier extends _$ShoppingListNotifier {
  @override
  Stream<List<ShoppingItem>> build(ShoppingListRef list) async* {
    final repository = await ref.watch(shoppingRepositoryProvider(list).future);
    yield* repository.watchItems();
  }

  Future<ShoppingCommandResult> add(ShoppingItemInput input) =>
      _run((repository) => repository.add(input));

  /// [base] 는 사용자가 고치기 시작할 때 본 항목이다.
  Future<ShoppingCommandResult> edit(
    ShoppingItem base,
    ShoppingItemInput input, {
    AssigneeChange? assignee,
  }) => _run(
    (repository) =>
        repository.edit(base.id, input, base: base, assignee: assignee),
  );

  Future<ShoppingCommandResult> setChecked(
    String id, {
    required bool checked,
  }) => _run((repository) => repository.setChecked(id, checked: checked));

  Future<ShoppingCommandResult> delete(Set<String> ids) =>
      _run((repository) => repository.softDelete(ids));

  Future<ShoppingCommandResult> undoDelete(Set<String> ids) =>
      _run((repository) => repository.restore(ids));

  /// DB 를 다시 열고 목록을 다시 구독한다.
  void retry() {
    ref
      ..invalidate(databasePathProvider)
      ..invalidate(appDatabaseProvider)
      ..invalidateSelf();
  }

  Future<ShoppingCommandResult> _run(
    Future<void> Function(ShoppingRepository repository) command,
  ) async {
    try {
      await command(await ref.read(shoppingRepositoryProvider(list).future));
      return ShoppingCommandResult.success;
    } on ShoppingItemNotFoundException {
      return ShoppingCommandResult.notFound;
    } on ShoppingListGoneException {
      return ShoppingCommandResult.listGone;
    } on Object catch (error) {
      // 항목 내용이 섞일 수 있어 오류 메시지는 남기지 않고 종류만 남긴다.
      developer.log('쓰기 실패: ${error.runtimeType}', name: 'shopping');
      return ShoppingCommandResult.failed;
    }
  }
}
