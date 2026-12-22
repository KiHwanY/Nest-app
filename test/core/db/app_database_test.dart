import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/db/database_path.dart';
import 'package:nest/sync/local_table_spec.dart';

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
      final spec = appTableSpecs.single;
      final broken = LocalTableSpec(
        name: spec.name,
        columns: {...spec.columns}..remove('quantity'),
        localOnly: spec.localOnly,
      );

      expect(_differences(database.allTables, [broken]), hasLength(1));
    });

    test('엔진이 만든 실제 뷰의 컬럼이 drift 정의와 일치한다', () async {
      for (final table in database.allTables) {
        final rows = await database
            .customSelect('PRAGMA table_info("${table.actualTableName}")')
            .get();

        expect(
          {
            for (final row in rows)
              row.read<String>('name'): row.read<String>('type').toUpperCase(),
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

  test('provider 는 지정한 경로의 DB 를 연다', () async {
    final container = ProviderContainer.test(
      overrides: [
        databasePathProvider.overrideWith(
          (ref) async => createTemporaryDatabasePath(),
        ),
      ],
    );

    final opened = await container.read(appDatabaseProvider.future);

    expect(await opened.select(opened.shoppingItems).get(), isEmpty);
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
