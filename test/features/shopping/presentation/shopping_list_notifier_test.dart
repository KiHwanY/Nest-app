import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/db/database_path.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/presentation/shopping_list_notifier.dart';

import '../../../support/fake_list_directory.dart';
import '../../../support/fake_shopping_repository.dart';
import '../../../support/test_database.dart';

void main() {
  late FakeShoppingRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = FakeShoppingRepository();
    container = ProviderContainer.test(
      overrides: [...shoppingOverrides(repository)],
    )..listen(shoppingListProvider(const DeviceList()), (_, _) {});
  });

  test('추가한 항목이 스트림을 통해 상태에 나타난다', () async {
    final notifier = container.read(
      shoppingListProvider(const DeviceList()).notifier,
    );
    expect(
      await container.read(shoppingListProvider(const DeviceList()).future),
      isEmpty,
    );

    final result = await notifier.add(ShoppingItemInput.parse(name: '우유'));
    await pumpEventQueue();

    expect(result, ShoppingCommandResult.success);
    expect(
      container
          .read(shoppingListProvider(const DeviceList()))
          .requireValue
          .single
          .name,
      '우유',
    );
  });

  test('쓰기 실패와 없는 항목을 구분해 알린다', () async {
    final notifier = container.read(
      shoppingListProvider(const DeviceList()).notifier,
    );

    expect(
      await notifier.setChecked('missing', checked: true),
      ShoppingCommandResult.notFound,
    );

    repository.writeError = Exception('disk full');
    expect(
      await notifier.add(ShoppingItemInput.parse(name: '우유')),
      ShoppingCommandResult.failed,
    );
  });

  test('다시 시도하면 실제 DB 를 새로 열고 기존 항목을 보여준다', () async {
    final path = createTemporaryDatabasePath();
    final real = ProviderContainer(
      overrides: [databasePathProvider.overrideWith((ref) async => path)],
    )..listen(shoppingListProvider(const DeviceList()), (_, _) {});
    final notifier = real.read(
      shoppingListProvider(const DeviceList()).notifier,
    );
    await notifier.add(ShoppingItemInput.parse(name: '우유'));
    final before = await real.read(appDatabaseProvider.future);

    notifier.retry();

    final after = await real.read(appDatabaseProvider.future);
    expect(after, isNot(same(before)));
    final items = await real.read(
      shoppingListProvider(const DeviceList()).future,
    );
    expect(items.single.name, '우유');
    // 이전 DB 와 새 DB 모두 멈추지 않고 닫힌다.
    await before.close().timeout(const Duration(seconds: 5));
    real.dispose();
    await after.close().timeout(const Duration(seconds: 5));
  });

  test('DB 를 열지 못하면 오류가 되고, 다시 시도하면 회복한다', () async {
    var path = '/missing-directory/nest.db';
    final good = createTemporaryDatabasePath();
    final real =
        ProviderContainer(
          overrides: [databasePathProvider.overrideWith((ref) async => path)],
        )..listen(
          shoppingListProvider(const DeviceList()),
          (_, _) {},
          onError: (_, _) {},
        );
    await expectLater(
      real.read(shoppingListProvider(const DeviceList()).future),
      throwsA(anything),
    );

    path = good;
    real.read(shoppingListProvider(const DeviceList()).notifier).retry();

    expect(
      await real.read(shoppingListProvider(const DeviceList()).future),
      isEmpty,
    );
    final database = await real.read(appDatabaseProvider.future);
    real.dispose();
    await database.close().timeout(const Duration(seconds: 5));
  });
}
