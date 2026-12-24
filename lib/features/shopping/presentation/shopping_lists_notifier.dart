import 'dart:developer' as developer;

import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/db/database_path.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/features/shopping/data/drift_list_directory.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'shopping_lists_notifier.g.dart';

@Riverpod(retry: noRetry)
class ShoppingListsNotifier extends _$ShoppingListsNotifier {
  @override
  Stream<ShoppingLists> build() async* {
    final directory = await ref.watch(listDirectoryProvider.future);
    yield* directory.watch();
  }

  /// DB 를 여는 것부터 다시 한다.
  void retry() => ref
    ..invalidate(databasePathProvider)
    ..invalidate(appDatabaseProvider)
    ..invalidateSelf();

  Future<void> select(ShoppingListRef list) async {
    try {
      await (await ref.read(listDirectoryProvider.future)).select(list);
    } on Object catch (error) {
      developer.log('목록 선택 실패: ${error.runtimeType}', name: 'shopping');
    }
  }
}
