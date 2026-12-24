// 1단계 QA 보강: 손상 행, 저장값, DB 수명 주기.
import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/db/database_path.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/presentation/shopping_list_notifier.dart';

import '../../../support/fake_clock.dart';
import '../../../support/test_database.dart';

void main() {
  Future<(AppDatabase, DriftShoppingRepository)> open() async {
    final database = await openTestDatabase(createTemporaryDatabasePath());
    addTearDown(database.close);
    return (
      database,
      DriftShoppingRepository(database, UuidV7IdGenerator(), FakeClock()),
    );
  }

  ShoppingItemInput input(String name, [String? quantity]) =>
      ShoppingItemInput.parse(name: name, quantity: quantity);

  test('AC10 name 만 NULL 인 행은 빠지고 정상 2건이 나온다', () async {
    final (database, repository) = await open();
    await repository.add(input('우유'));
    await repository.add(input('계란'));
    await database.customStatement(
      'INSERT INTO local_shopping_items (id, updated_at) '
      "VALUES ('broken', '2026-12-22T09:00:00.000Z')",
    );

    expect(await repository.watchItems().first, hasLength(2));
  });

  test('AC11 다듬은 값이 DB 에 저장된다', () async {
    final (database, repository) = await open();
    await repository.add(input(' 우유 ', ' '));
    await repository.add(input('👨‍👩‍👧' * 100, '1' * 20));

    final rows = await database
        .customSelect(
          'SELECT name, quantity FROM local_shopping_items ORDER BY id',
        )
        .get();

    expect(rows.first.read<String>('name'), '우유');
    expect(rows.first.readNullable<String>('quantity'), isNull);
    expect(rows.last.read<String>('name'), '👨‍👩‍👧' * 100);
  });

  test('close 를 동시에 두 번 불러도 끝난다', () async {
    final database = await openTestDatabase(createTemporaryDatabasePath());

    await Future.wait([database.close(), database.close()])
        .timeout(const Duration(seconds: 5));
  });

  test('DB 를 여는 중에 container 를 정리해도 멈추지 않는다', () async {
    final path = createTemporaryDatabasePath();
    final container = ProviderContainer(
      overrides: [databasePathProvider.overrideWith((ref) async => path)],
    );
    final opening = container.read(appDatabaseProvider.future);
    final outcome = opening.then<Object>(
      (_) => 'opened',
      onError: (Object error) => error,
    );
    await Future<void>.delayed(Duration.zero);
    container.dispose();

    final result = await outcome.timeout(const Duration(seconds: 5));
    expect(result, anyOf('opened', isA<StateError>()));
  });

  test('손상된 DB 파일은 오류가 되고, 파일을 치운 뒤 다시 시도하면 회복한다', () async {
    final path = createTemporaryDatabasePath();
    File(path).writeAsStringSync('this is not a database' * 500);
    final container =
        ProviderContainer(
          overrides: [databasePathProvider.overrideWith((ref) async => path)],
        )..listen(
          shoppingListProvider(const DeviceList()),
          (_, _) {},
          onError: (_, _) {},
        );

    await expectLater(
      container
          .read(shoppingListProvider(const DeviceList()).future)
          .timeout(const Duration(seconds: 15)),
      throwsA(isNot(isA<TimeoutException>())),
    );
    final state = container.read(shoppingListProvider(const DeviceList()));
    expect(state.hasError, isTrue);

    File(path).deleteSync();
    container.read(shoppingListProvider(const DeviceList()).notifier).retry();

    expect(
      await container.read(shoppingListProvider(const DeviceList()).future),
      isEmpty,
    );
    final database = await container.read(appDatabaseProvider.future);
    container.dispose();
    await database.close().timeout(const Duration(seconds: 5));
  });

  test('다시 시도한 뒤에도 쓰기가 목록에 반영된다', () async {
    final path = createTemporaryDatabasePath();
    final container = ProviderContainer(
      overrides: [databasePathProvider.overrideWith((ref) async => path)],
    )..listen(shoppingListProvider(const DeviceList()), (_, _) {});
    final notifier = container.read(
      shoppingListProvider(const DeviceList()).notifier,
    );
    await notifier.add(input('우유'));

    notifier.retry();
    await container.read(shoppingListProvider(const DeviceList()).future);
    final result = await notifier.add(input('계란'));
    for (var i = 0; i < 200; i++) {
      if (container
              .read(shoppingListProvider(const DeviceList()))
              .value
              ?.length ==
          2) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(result, ShoppingCommandResult.success);
    expect(
      container.read(shoppingListProvider(const DeviceList())).requireValue,
      hasLength(2),
    );
    final database = await container.read(appDatabaseProvider.future);
    container.dispose();
    await database.close().timeout(const Duration(seconds: 5));
  });
}
