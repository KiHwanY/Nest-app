import 'package:powersync/powersync.dart';

typedef Owner = ({String accountId, bool isSuspended});

/// 동기화 데이터의 주인 기록과, 그가 보내지 못한 변경의 수.
final class OwnerRecord {
  const new(this._database);

  final PowerSyncDatabase _database;

  Future<Owner?> read() async {
    final row = await _database.getOptional(
      'SELECT account_id, is_suspended FROM sync_owner',
    );
    if (row == null) return null;
    return (
      accountId: row['account_id'] as String,
      isSuspended: row['is_suspended'] == 1,
    );
  }

  Future<void> write(String accountId) =>
      _database.writeTransaction((tx) async {
        await tx.execute('DELETE FROM sync_owner');
        await tx.execute(
          'INSERT INTO sync_owner (id, account_id, is_suspended) '
          "VALUES ('owner', ?, 0)",
          [accountId],
        );
      });

  /// 데이터를 숨긴다. [unlessPending] 이면 보내지 못한 변경이 있을 때 그대로 두고
  /// false 를 돌려준다. 세는 것과 숨기는 것 사이에는 아무도 쓰지 못한다.
  Future<bool> hide({bool unlessPending = false}) =>
      _database.writeTransaction((tx) async {
        if (unlessPending && _toCount(await tx.get(_pending)) > 0) return false;
        await tx.execute('UPDATE sync_owner SET is_suspended = 1');
        return true;
      });

  Future<void> delete() => _database.execute('DELETE FROM sync_owner');

  /// 같은 항목을 여러 번 고쳐도 1이다.
  Future<int> countPending() async => _toCount(await _database.get(_pending));

  static const _pending =
      "SELECT count(DISTINCT data ->> 'type' || ' ' || (data ->> 'id')) AS n "
      'FROM ps_crud';

  static int _toCount(Map<String, Object?> row) => row['n']! as int;
}
