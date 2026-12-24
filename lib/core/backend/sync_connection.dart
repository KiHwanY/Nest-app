import 'dart:async';
import 'dart:developer' as developer;

import 'package:nest/core/backend/backend_client.dart';
import 'package:nest/core/backend/supabase_sync_backend.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'sync_connection.g.dart';

/// 로그인 상태를 따라 동기화를 켜고 끈다. 사용자가 직접 로그아웃할 때는 보내지
/// 못한 변경을 먼저 물어야 하므로, 여기서는 버리지 않고 보관만 한다.
final class SyncConnection {
  new(
    this._client,
    this._engine,
    this._endpoint, {
    this._retryDelay = const Duration(seconds: 5),
  }) {
    _subscription = _client.auth.onAuthStateChange.listen(
      (state) => _follow(state.session?.user.id),
      // 오프라인에서 토큰 갱신이 실패해도 오류가 온다. 세션은 그대로다.
      onError: (Object _) {},
    );
    _follow(_client.auth.currentUser?.id);
  }

  final SupabaseClient _client;
  final SyncEngine _engine;
  final Uri _endpoint;
  final Duration _retryDelay;
  late final StreamSubscription<AuthState> _subscription;
  String? _userId;
  bool _hasStarted = false;
  bool _isDisposed = false;
  Timer? _retry;

  void _follow(String? userId) {
    if (_hasStarted && userId == _userId) return;
    _hasStarted = true;
    _userId = userId;
    _retry?.cancel();
    unawaited(_apply(userId));
  }

  Future<void> _apply(String? userId) async {
    try {
      if (userId == null) {
        await _engine.endSession(unsent: UnsentPolicy.hide);
      } else {
        await _engine.connect(
          SupabaseSyncBackend(_client, endpoint: _endpoint, userId: userId),
        );
      }
    } on Object catch (error) {
      developer.log('동기화 연결 실패: ${error.runtimeType}', name: 'sync');
      // 기다리는 사이에 계정이 바뀌었으면 그쪽에서 새로 연결한다.
      if (_isDisposed || userId != _userId) return;
      _retry?.cancel();
      _retry = Timer(_retryDelay, () => unawaited(_apply(userId)));
    }
  }

  Future<void> dispose() {
    _isDisposed = true;
    _retry?.cancel();
    return _subscription.cancel();
  }
}

/// 서버 설정이 없으면 아무것도 하지 않는다.
@Riverpod(keepAlive: true, retry: noRetry)
Future<void> syncConnection(Ref ref) async {
  final config = ref.watch(backendConfigProvider);
  if (config == null) return;
  final database = await ref.watch(appDatabaseProvider.future);
  final client = await ref.watch(backendClientProvider.future);
  if (client == null || !ref.mounted) return;
  final connection = SyncConnection(client, database.sync, config.syncUrl);
  ref.onDispose(connection.dispose);
}
