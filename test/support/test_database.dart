import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/sync/powersync/powersync_local_store.dart';

/// 테스트가 끝나면 지워지는 임시 DB 파일 경로.
String createTemporaryDatabasePath() {
  final directory = Directory.systemTemp.createTempSync('nest_test');
  addTearDown(() => directory.deleteSync(recursive: true));
  return '${directory.path}/nest.db';
}

Future<AppDatabase> openTestDatabase(String path) async => AppDatabase(
  await openPowerSyncLocalStore(
    path: path,
    tables: appTableSpecs,
    retryDelay: const Duration(milliseconds: 100),
  ),
);
