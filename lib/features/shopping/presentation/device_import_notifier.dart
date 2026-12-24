import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nest/core/db/sync_providers.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/features/shopping/data/drift_device_list_importer.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'device_import_notifier.g.dart';

/// 이 휴대폰 목록에서 [groupId] 로 가져올 수 있는 항목 수.
@Riverpod(retry: noRetry)
class DeviceImportNotifier extends _$DeviceImportNotifier {
  @override
  Stream<int> build(String groupId) async* {
    // 다 받기 전에는 이미 가져온 항목을 없는 것으로 셀 수 있다.
    final hasSynced = ref.watch(
      syncStateProvider.select((sync) => sync.value?.hasSynced ?? false),
    );
    if (!hasSynced) {
      yield 0;
      return;
    }
    final importer = await ref.watch(deviceListImporterProvider.future);
    yield* importer.watchImportable(groupId);
  }

  /// 새로 넣은 수. 실패하면 null 이고 아무것도 넣지 않았다.
  Future<int?> importAll() async {
    try {
      final importer = await ref.read(deviceListImporterProvider.future);
      return await importer.importTo(groupId);
    } on Object catch (error) {
      _log(error);
      return null;
    }
  }

  Future<void> dismiss() async {
    try {
      final importer = await ref.read(deviceListImporterProvider.future);
      await importer.dismiss(groupId);
    } on Object catch (error) {
      _log(error);
    }
  }

  void _log(Object error) =>
      developer.log('가져오기 실패: ${error.runtimeType}', name: 'shopping');
}

@Riverpod(retry: noRetry)
Stream<bool> importDismissed(Ref ref, String groupId) async* {
  final importer = await ref.watch(deviceListImporterProvider.future);
  yield* importer.watchDismissed(groupId);
}
