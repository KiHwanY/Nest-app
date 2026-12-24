import 'dart:async';
import 'dart:developer' as developer;

import 'package:nest/core/db/app_database.dart';
import 'package:nest/sync/sync_engine.dart';

/// 로컬에 저장한 내 이름과, 로그아웃할 때 지울 서버 사본.
final class ProfileCache {
  new(this._database, this._readUserId);

  final AppDatabase _database;

  /// 지금 로그인한 계정. 없으면 null.
  final String? Function() _readUserId;
  StreamSubscription<SyncState>? _hiding;

  Future<void> dispose() async {
    await _hiding?.cancel();
  }

  /// 로그아웃하면 비우므로 로그인 상태를 따로 볼 필요가 없다.
  Stream<String?> watchName() {
    final query = _database.select(_database.cachedProfiles)
      ..where((t) => t.displayName.isNotNull());
    return query.watch().map((rows) {
      final id = _readUserId();
      for (final row in rows) {
        if (row.id == id) return row.displayName;
      }
      return null;
    }).distinct();
  }

  Future<void> save(String id, String name) => _database.transaction(() async {
    // 응답을 기다리는 사이에 로그아웃했거나 다른 계정으로 바꿨으면 버린다.
    if (_readUserId() != id) return;
    await _database.delete(_database.cachedProfiles).go();
    await _database
        .into(_database.cachedProfiles)
        .insert(CachedProfilesCompanion.insert(id: id, displayName: name));
  });

  /// 동기화 데이터가 아직 보이는데 고른 목록을 먼저 지우면, 화면이 다른 그룹으로
  /// 넘어간다. 동기화 계층이 데이터를 숨길 때까지 기다린다.
  void clearWhenHidden() {
    unawaited(_hiding?.cancel());
    _hiding = _database.sync.watchState().listen((state) {
      if (state.ownerId != null && !state.isSuspended) return;
      unawaited(_hiding?.cancel());
      unawaited(clear());
    }, onError: (Object _) {});
  }

  /// 로그인한 계정이 있으면 아무것도 지우지 않는다.
  Future<void> clear() async {
    try {
      await _database.transaction(() async {
        if (_readUserId() != null) return;
        await _database.clearServerCache();
      });
    } on Object catch (error) {
      developer.log('캐시 정리 실패: ${error.runtimeType}', name: 'auth');
    }
  }
}
