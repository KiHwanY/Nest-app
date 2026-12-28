import 'dart:async';

import 'package:nest/features/shopping/domain/device_list_importer.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/domain/shopping_repository.dart';

/// 가져올 수 있는 수를 시험이 정한다.
final class FakeDeviceListImporter implements DeviceListImporter {
  new({this._count = 0, this.device});

  /// 거부된 항목을 담을 이 휴대폰 목록.
  final ShoppingRepository? device;

  int _count;
  bool _isDismissed = false;
  final StreamController<void> _changes = StreamController.broadcast();

  /// null 이 아니면 가져오기가 이 오류로 실패한다.
  Object? importError;
  final List<String> imported = [];

  Stream<T> _watch<T>(T Function() read) => Stream<T>.multi((listener) {
    listener.add(read());
    final subscription = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = subscription.cancel;
  }).distinct();

  @override
  Stream<int> watchImportable(String groupId) => _watch(() => _count);

  @override
  Future<int> importTo(String groupId) async {
    if (importError case final error?) {
      // 시험이 정한 오류를 그대로 던진다.
      // ignore: only_throw_errors
      throw error;
    }
    final added = _count;
    imported.add(groupId);
    _count = 0;
    _changes.add(null);
    return added;
  }

  @override
  Future<void> keepRejected(String recordId, ShoppingItemInput item) async {
    await device?.add(item);
  }

  @override
  Stream<bool> watchDismissed(String groupId) => _watch(() => _isDismissed);

  @override
  Future<void> dismiss(String groupId) async {
    _isDismissed = true;
    _changes.add(null);
  }
}
