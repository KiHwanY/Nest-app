import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/sync/local_table_spec.dart';
import 'package:nest/sync/powersync/powersync_local_store.dart';

/// 테스트가 끝나면 지워지는 임시 DB 파일 경로.
String createTemporaryDatabasePath() {
  final directory = Directory.systemTemp.createTempSync('nest_test');
  addTearDown(() => directory.deleteSync(recursive: true));
  return '${directory.path}/nest.db';
}

/// [tables] 로 이전 버전의 앱이 만든 DB 를 흉내 낼 수 있다.
Future<AppDatabase> openTestDatabase(
  String path, {
  List<LocalTableSpec> tables = appTableSpecs,
}) async => AppDatabase(
  await openPowerSyncLocalStore(
    path: path,
    tables: tables,
    retryDelay: const Duration(milliseconds: 100),
  ),
);
