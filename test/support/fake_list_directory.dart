import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:nest/core/db/sync_providers.dart';
import 'package:nest/features/shopping/data/drift_device_list_importer.dart';
import 'package:nest/features/shopping/data/drift_list_directory.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_repository.dart';

import 'fake_device_list_importer.dart';
import 'fake_sync_engine.dart';

/// 목록의 상태를 시험이 정한다.
final class FakeListDirectory implements ListDirectory {
  new([this._lists = const ShoppingLists(current: DeviceList())]);

  ShoppingLists _lists;
  final StreamController<void> _changes = StreamController.broadcast();
  final List<ShoppingListRef> selected = [];

  ShoppingLists get lists => _lists;
  set lists(ShoppingLists value) {
    _lists = value;
    _changes.add(null);
  }

  @override
  Stream<ShoppingLists> watch() => Stream.multi((listener) {
    listener.add(_lists);
    final subscription = _changes.stream.listen((_) => listener.add(_lists));
    listener.onCancel = subscription.cancel;
  });

  @override
  Future<void> select(ShoppingListRef list) async {
    selected.add(list);
    lists = _lists.copyWith(current: list, isLost: false);
  }
}

/// 장보기 화면이 DB 없이 돌게 한다. [byGroup] 에 없는 목록은 [device] 를 쓴다.
List<Override> shoppingOverrides(
  ShoppingRepository device, {
  FakeListDirectory? directory,
  Map<String, ShoppingRepository> byGroup = const {},
  FakeSyncEngine? engine,
  FakeDeviceListImporter? importer,
}) {
  final lists = directory ?? FakeListDirectory();
  final sync = engine ?? FakeSyncEngine();
  return [
    syncEngineProvider.overrideWith((ref) async => sync),
    listDirectoryProvider.overrideWith((ref) async => lists),
    deviceListImporterProvider.overrideWith(
      (ref) async => importer ?? FakeDeviceListImporter(device: device),
    ),
    shoppingRepositoryProvider.overrideWith(
      (ref, list) async => switch (list) {
        GroupList(:final groupId) => byGroup[groupId] ?? device,
        DeviceList() => device,
      },
    ),
  ];
}
