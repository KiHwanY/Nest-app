import 'package:drift/drift.dart' show QueryExecutor, QueryInterceptor;
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/shopping/data/drift_device_list_importer.dart';
import 'package:nest/features/shopping/data/drift_group_shopping_repository.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/group_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';

import '../../../support/fake_clock.dart';
import '../../../support/fake_sync_engine.dart';

/// 그룹 목록에 [after] 개를 넣은 뒤 한 번 실패한다.
final class _FailingInsert extends QueryInterceptor {
  int? after;

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (after case final left? when statement.contains('"shopping_items"')) {
      if (left == 0) {
        after = null;
        throw Exception('쓰기 실패');
      }
      after = left - 1;
    }
    return await executor.runInsert(statement, args);
  }
}

void main() {
  late AppDatabase database;
  late DriftDeviceListImporter importer;
  late FakeSyncEngine engine;
  late _FailingInsert failing;
  late List<Map<String, Object?>> originals;

  DriftGroupShoppingRepository list(String groupId) =>
      DriftGroupShoppingRepository(
        database,
        UuidV7IdGenerator(),
        FakeClock(),
        groupId: groupId,
      );

  Future<List<Map<String, Object?>>> rows(String table) async => [
    for (final row
        in await database
            .customSelect('SELECT * FROM $table ORDER BY id')
            .get())
      row.data,
  ];

  setUp(() async {
    engine = FakeSyncEngine();
    failing = _FailingInsert();
    database = await openDatabaseWith(engine, interceptor: failing);
    addTearDown(database.close);
    await arriveGroup(database, 'home', '우리집', members: {'a': '엄마'});
    await arriveGroup(database, 'office', '회사', members: {'a': '엄마'});
    final device = DriftShoppingRepository(
      database,
      UuidV7IdGenerator(),
      FakeClock(),
    );
    await device.add(ShoppingItemInput.parse(name: '우유', quantity: '2개'));
    final egg = await device.add(ShoppingItemInput.parse(name: '계란'));
    await device.setChecked(egg, checked: true);
    await device.add(ShoppingItemInput.parse(name: '쌀'));
    await device.softDelete({
      await device.add(ShoppingItemInput.parse(name: '지운 것')),
    });
    originals = await rows('local_shopping_items');
    expect(originals, hasLength(4));
    // DB 를 닫기 전에, 어떤 경우에도 원본이 그대로인지 본다.
    addTearDown(() async {
      expect(await rows('local_shopping_items'), originals);
    });
    importer = DriftDeviceListImporter(
      database,
      UuidV7IdGenerator(),
      FakeClock(DateTime.utc(2026, 12, 24)),
    );
  });

  test('지우지 않은 항목만 순서와 값을 지켜 한 번만 복사한다', () async {
    expect(await importer.watchImportable('home').first, 3);
    expect(await importer.importTo('home'), 3);
    expect(await importer.watchImportable('home').first, 0);
    expect(await importer.importTo('home'), 0);

    final items = await list('home').watchItems().first;
    expect(items.map((item) => (item.name, item.quantity, item.isChecked)), [
      ('쌀', null, false),
      ('우유', '2개', false),
      ('계란', null, true),
    ]);
    final ids = {for (final row in originals) row['id']};
    expect(items.where((item) => ids.contains(item.id)), isEmpty);
  });

  test('동시에 두 번 불러도 한 번만 들어간다', () async {
    final added = await Future.wait([
      importer.importTo('home'),
      importer.importTo('home'),
    ]);
    expect(added, unorderedEquals([3, 0]));
    expect(await rows('shopping_items'), hasLength(3));
  });

  test('중간에 실패하면 아무것도 남지 않고, 다시 하면 모두 들어간다', () async {
    failing.after = 2;
    await expectLater(importer.importTo('home'), throwsException);
    expect(failing.after, isNull);
    expect(await rows('shopping_items'), isEmpty);
    expect(await rows('local_shopping_copies'), isEmpty);
    expect(await importer.importTo('home'), 3);
  });

  test('두 그룹에 각각 다른 id 로 들어간다', () async {
    expect(await importer.importTo('home'), 3);
    expect(await importer.watchImportable('office').first, 3);
    expect(await importer.importTo('office'), 3);
    final all = await rows('shopping_items');
    expect({for (final row in all) row['id']}, hasLength(6));
  });

  test('보내지 못하고 비워진 뒤 다시 하면 같은 id 로 들어간다', () async {
    await importer.importTo('home');
    final first = [for (final row in await rows('shopping_items')) row['id']];
    await database.customStatement('DELETE FROM shopping_items');
    expect(await importer.importTo('home'), 3);
    expect([for (final row in await rows('shopping_items')) row['id']], first);
  });

  test('그룹에서 지운 항목은 되살리지 않고 새로 적은 것만 가져온다', () async {
    await importer.importTo('home');
    final home = list('home');
    final milk = (await home.watchItems().first).firstWhere(
      (item) => item.name == '우유',
    );
    await home.softDelete({milk.id});
    expect(await importer.watchImportable('home').first, 0);
    expect(await importer.importTo('home'), 0);
    expect(await home.watchItems().first, hasLength(2));
  });

  test('사라진 그룹이나 끝나는 세션에는 아무것도 넣지 않는다', () async {
    final gone = throwsA(isA<ShoppingListGoneException>());
    await expectLater(importer.importTo('없음'), gone);
    engine.state = engine.state.copyWith(isSuspended: true);
    await expectLater(importer.importTo('home'), gone);
    expect(await rows('shopping_items'), isEmpty);
    expect(await rows('local_shopping_copies'), isEmpty);
  });

  test('거부된 추가를 담아도 원본이 있으면 두 개가 되지 않는다', () async {
    await importer.importTo('home');
    final milk = (await list(
      'home',
    ).watchItems().first).firstWhere((item) => item.name == '우유');
    // 서버가 거부하면 그 행은 이 기기에서 사라진다.
    await database.customStatement('DELETE FROM shopping_items');
    final input = ShoppingItemInput.parse(name: '우유', quantity: '2개');
    await importer.keepRejected(milk.id, input);
    expect(await rows('local_shopping_items'), originals);
    expect(await importer.importTo('home'), 3);
  });

  group('거부된 추가를 담으면 하나 늘어난다', () {
    final milk = ShoppingItemInput.parse(name: '우유', quantity: '2개');
    late String copiedId;

    setUp(() async {
      await importer.importTo('home');
      copiedId = (await list(
        'home',
      ).watchItems().first).firstWhere((item) => item.name == '우유').id;
    });

    /// 담은 뒤의 이 휴대폰 목록. 원본 검사를 위해 새 행은 지운다.
    Future<List<Object?>> keep(String recordId, ShoppingItemInput item) async {
      await importer.keepRejected(recordId, item);
      final known = {for (final row in originals) row['id']};
      final added = [
        for (final row in await rows('local_shopping_items'))
          if (!known.contains(row['id'])) row,
      ];
      for (final row in added) {
        await database.customStatement(
          'DELETE FROM local_shopping_items WHERE id = ?',
          [row['id']],
        );
      }
      return [for (final row in added) row['name']];
    }

    test('가져온 것이 아닐 때', () async {
      expect(await keep('그룹에서 적은 것', milk), ['우유']);
    });

    test('가져온 뒤 그룹에서 고쳤을 때', () async {
      final edited = ShoppingItemInput.parse(name: '두유', quantity: '3개');
      expect(await keep(copiedId, edited), ['두유']);
    });

    test('원본을 이미 지웠을 때', () async {
      final original = originals.firstWhere((row) => row['name'] == '우유');
      Future<void> setDeleted(Object? at) => database.customStatement(
        'UPDATE local_shopping_items SET deleted_at = ? WHERE id = ?',
        [at, original['id']],
      );
      await setDeleted('2026-12-24T00:00:00.000Z');
      expect(await keep(copiedId, milk), ['우유']);
      await setDeleted(null);
    });
  });

  test('접은 안내는 그 그룹에서만 접히고, 로그아웃하면 잊는다', () async {
    expect(await importer.watchDismissed('home').first, isFalse);
    await importer.dismiss('home');
    await importer.dismiss('home');
    expect(await importer.watchDismissed('home').first, isTrue);
    expect(await importer.watchDismissed('office').first, isFalse);
    await importer.importTo('home');
    await database.clearServerCache();
    expect(await importer.watchDismissed('home').first, isFalse);
    // 복사 기록은 남아야 다시 가져와도 겹치지 않는다.
    expect(await rows('local_shopping_copies'), hasLength(3));
  });
}
