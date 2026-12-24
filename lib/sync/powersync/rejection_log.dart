import 'dart:convert';

import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:powersync/powersync.dart';

/// 거부된 항목의 기록 중 지금 데이터 주인의 것. 기록은 업로드 큐가 남긴다.
final class RejectionLog {
  const new(this._database);

  static const _ofOwner = 'account_id = (SELECT account_id FROM sync_owner)';

  /// 세션이 끊겨 숨긴 동안에는 항목의 이름도 보이지 않는다.
  static const _visible =
      'account_id = '
      '(SELECT account_id FROM sync_owner WHERE is_suspended = 0)';

  final PowerSyncDatabase _database;

  Future<List<SyncRejection>> read() async {
    final rows = await _database.getAll(
      'SELECT * FROM sync_rejections WHERE $_visible ORDER BY id',
    );
    return [
      for (final row in rows)
        SyncRejection(
          table: row['table_name'] as String,
          recordId: row['record_id'] as String,
          kind: MutationKind.values.byName(row['kind'] as String),
          reason: row['reason'] as String,
          data: jsonDecode(row['data'] as String) as Map<String, Object?>,
        ),
    ];
  }

  Future<void> dismiss(Set<String> recordIds) => _database.execute(
    'DELETE FROM sync_rejections WHERE $_visible '
    'AND record_id IN (SELECT value FROM json_each(?))',
    [jsonEncode(recordIds.toList())],
  );

  Future<void> forgetAll() =>
      _database.execute('DELETE FROM sync_rejections WHERE $_ofOwner');
}
