import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/sync/local_table_spec.dart';
import 'package:nest/sync/powersync/powersync_local_store.dart';

void main() {
  late Directory directory;
  setUp(() => directory = Directory.systemTemp.createTempSync('nest_store'));
  tearDown(() => directory.deleteSync(recursive: true));

  test('닫았다가 다시 열어도 로컬 테이블의 값이 남는다', () async {
    const notes = LocalTableSpec(
      name: 'local_notes',
      columns: {'body': LocalColumnType.text},
      localOnly: true,
    );
    final path = '${directory.path}/nest.db';

    final firstStore = await openPowerSyncLocalStore(
      path: path,
      tables: [notes],
    );
    final first = _TestDatabase(firstStore.executor);
    await first.customStatement(
      "INSERT INTO local_notes (id, body) VALUES ('1', '우유')",
    );
    await first.close();
    await firstStore.close();

    final store = await openPowerSyncLocalStore(path: path, tables: [notes]);
    final second = _TestDatabase(store.executor);
    final rows = await second
        .customSelect('SELECT id, body FROM local_notes')
        .get();

    expect(rows.map((row) => row.data), [
      {'id': '1', 'body': '우유'},
    ]);
    await second.close();
    await store.close();
  });

  test('열 수 없는 경로이면 예외를 던진다', () async {
    await expectLater(
      openPowerSyncLocalStore(
        path: '${directory.path}/missing/nest.db',
        tables: const [],
      ),
      throwsA(anything),
    );
  });
}

final class _TestDatabase extends GeneratedDatabase {
  new(super.executor);

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  int get schemaVersion => 1;
}
