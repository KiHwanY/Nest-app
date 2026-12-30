import 'package:nest/core/db/app_database.dart';

/// 그룹 데이터를 지금 써도 되는지. 쓰기와 같은 트랜잭션에서 부른다.
Future<bool> canWriteToGroup(AppDatabase database, String groupId) async {
  // 세션을 끝내는 중이다. 이제 쓰면 보내지 못하고 지워질 수 있다.
  if ((await database.sync.watchState().first).isSuspended) return false;
  final query = database.select(database.syncedGroups)
    ..where((t) => t.id.equals(groupId));
  return await query.getSingleOrNull() != null;
}
