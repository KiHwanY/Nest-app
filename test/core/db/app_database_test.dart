import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/db/database_path.dart';
import 'package:nest/features/shopping/data/shopping_items_table.dart';
import 'package:nest/sync/local_table_spec.dart';
import 'package:nest/sync/powersync/powersync_local_store.dart';

import '../../support/test_database.dart';

void main() {
  group('스키마', () {
    late AppDatabase database;
    setUp(() async {
      database = await openTestDatabase(createTemporaryDatabasePath());
      addTearDown(database.close);
    });

    test('drift 테이블과 엔진 스펙이 일치한다', () {
      expect(_differences(database.allTables, appTableSpecs), isEmpty);
    });

    test('일치 검사는 빠진 컬럼을 찾아낸다', () {
      final spec = appTableSpecs.first;
      final broken = LocalTableSpec(
        name: spec.name,
        columns: {...spec.columns}..remove('quantity'),
        localOnly: spec.localOnly,
      );

      expect(
        _differences(database.allTables, [broken, ...appTableSpecs.skip(1)]),
        hasLength(1),
      );
    });

    test('엔진이 만든 실제 뷰의 컬럼이 drift 정의와 일치한다', () async {
      for (final table in database.allTables) {
        final rows = await database
            .customSelect('PRAGMA table_info("${table.actualTableName}")')
            .get();

        expect(
          {
            for (final row in rows)
              // SQLite 는 INT 와 INTEGER 를 같은 타입으로 다룬다.
              row.read<String>('name'): switch (row
                  .read<String>('type')
                  .toUpperCase()) {
                'INT' => 'INTEGER',
                final type => type,
              },
          },
          {
            for (final column in table.$columns)
              column.name: _typeOf(column).name.toUpperCase(),
          },
        );
      }
    });

    test('SQL 기본값을 쓰지 않는다', () {
      final columns = database.allTables.expand((table) => table.$columns);

      expect(columns.where((column) => column.defaultValue != null), isEmpty);
    });
  });

  test('이전 버전의 DB 에 테이블을 추가해도 장보기 목록이 남는다', () async {
    final path = createTemporaryDatabasePath();
    // 1단계 앱이 만든 DB: 장보기 테이블만 있다.
    final old = await openPowerSyncLocalStore(
      path: path,
      tables: [localShoppingItemsSpec],
    );
    final oldDatabase = AppDatabase(old);
    await oldDatabase
        .into(oldDatabase.localShoppingItems)
        .insert(
          LocalShoppingItemsCompanion.insert(
            id: '1',
            name: '우유',
            updatedAt: DateTime.utc(2026),
          ),
        );
    await oldDatabase.close();

    final database = await openTestDatabase(path);
    addTearDown(database.close);

    expect(await database.select(database.cachedProfiles).get(), isEmpty);
    final items = await database.select(database.localShoppingItems).get();
    expect(items.single.name, '우유');
  });

  test('provider 는 지정한 경로의 DB 를 연다', () async {
    final container = ProviderContainer.test(
      overrides: [
        databasePathProvider.overrideWith(
          (ref) async => createTemporaryDatabasePath(),
        ),
      ],
    );

    final opened = await container.read(appDatabaseProvider.future);

    expect(await opened.select(opened.localShoppingItems).get(), isEmpty);
  });
}

List<String> _differences(
  Iterable<TableInfo<Table, Object?>> tables,
  List<LocalTableSpec> specs,
) {
  final drift = {
    for (final table in tables)
      for (final column in table.$columns)
        '${table.actualTableName}.${column.name}': _typeOf(column),
  };
  final engine = {
    for (final spec in specs) ...{
      '${spec.name}.id': LocalColumnType.text,
      for (final MapEntry(:key, :value) in spec.columns.entries)
        '${spec.name}.$key': value,
    },
  };
  return [
    for (final name in {...drift.keys, ...engine.keys})
      if (drift[name] != engine[name])
        '$name: drift=${drift[name]}, engine=${engine[name]}',
  ];
}

LocalColumnType _typeOf(GeneratedColumn<Object> column) =>
    switch (column.type) {
      // storeDateTimeAsText 를 켰으므로 날짜는 TEXT 로 저장된다.
      DriftSqlType.string || DriftSqlType.dateTime => LocalColumnType.text,
      DriftSqlType.int || DriftSqlType.bool => LocalColumnType.integer,
      DriftSqlType.double => LocalColumnType.real,
      final type => throw UnsupportedError('지원하지 않는 컬럼 타입: $type'),
    };
