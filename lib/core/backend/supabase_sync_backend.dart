import 'dart:developer' as developer;

import 'package:nest/core/backend/offline_error.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 로그인한 [userId] 한 명을 위한 연결. 계정이 바뀌면 새로 만든다.
final class SupabaseSyncBackend implements SyncBackend {
  new(
    this._client, {
    required this.endpoint,
    required this.userId,
    this._timeout = const Duration(seconds: 15),
  });

  final SupabaseClient _client;
  final Duration _timeout;

  /// 인증 서버가 마지막으로 갱신에 답한 뒤 지난 시간. 서버 설정이 틀리거나 기기
  /// 시계가 앞서면 새 토큰도 계속 거부되거나 만료로 보이는데, 그때마다 갱신하면
  /// 인증 서버의 요청 한도에 걸린다. 동기화 연결용 토큰만 제한한다. 업로드 요청은
  /// Supabase 클라이언트가 만료를 보고 스스로 갱신한다.
  final Stopwatch _sinceRefresh = Stopwatch();
  static const _minRefreshInterval = Duration(minutes: 1);

  @override
  final Uri endpoint;
  @override
  final String userId;

  @override
  Future<String> accessToken({required bool refresh}) async {
    var session = _requireSession();
    if ((refresh || session.isExpired) && !_hasJustRefreshed) {
      // 네트워크 문제로 실패하면 세션은 그대로이고 엔진이 다시 요청한다.
      await _refresh();
      session = _requireSession();
    }
    return session.accessToken;
  }

  bool get _hasJustRefreshed =>
      _sinceRefresh.isRunning && _sinceRefresh.elapsed < _minRefreshInterval;

  Future<void> _refresh() async {
    try {
      await _client.auth.refreshSession().timeout(_timeout);
    } on Object catch (error) {
      // 서버에 닿지 못했으면 연결되자마자 갱신할 수 있어야 한다.
      if (!isOfflineError(error)) _markRefreshed();
      rethrow;
    }
    _markRefreshed();
  }

  void _markRefreshed() {
    _sinceRefresh
      ..reset()
      ..start();
  }

  Session _requireSession() {
    final session = _client.auth.currentSession;
    if (session == null || session.user.id != userId) {
      throw const UploadException(UploadFailure.unauthorized);
    }
    return session;
  }

  @override
  Future<List<MutationResult>> upload(
    String function,
    List<SyncMutation> mutations,
  ) async {
    _requireSession();
    try {
      final reply = await _client
          .rpc<Object?>(
            function,
            params: {
              'user_id': userId,
              'changes': [
                for (final mutation in mutations)
                  {
                    'op': mutation.kind.name,
                    'id': mutation.id,
                    'data': mutation.data,
                    'previous': mutation.previous,
                  },
              ],
            },
          )
          .timeout(_timeout);
      return [for (final row in reply! as List<Object?>) _toResult(row)];
    } on Object catch (error) {
      final failure = classifyUploadError(error);
      developer.log(
        '업로드 실패: ${failure.name} '
        '${error is PostgrestException ? error.code : error.runtimeType}',
        name: 'sync',
      );
      switch (failure) {
        case UploadFailure.unauthorized:
          await _tryRefresh();
        case UploadFailure.accountGone:
          await _signOut();
        case _:
          break;
      }
      throw UploadException(failure);
    }
  }

  MutationResult _toResult(Object? row) {
    final values = row! as Map<String, Object?>;
    return MutationResult(
      MutationStatus.values.byName(values['status']! as String),
      reason: values['reason'] as String?,
    );
  }

  Future<void> _tryRefresh() async {
    if (_hasJustRefreshed) return;
    try {
      await _refresh();
    } on Object catch (error) {
      developer.log('토큰 갱신 실패: ${error.runtimeType}', name: 'sync');
    }
  }

  /// 다른 기기에서 지운 계정이다. 그 사이에 바뀐 계정은 건드리지 않는다.
  Future<void> _signOut() async {
    if (_client.auth.currentUser?.id != userId) return;
    try {
      await _client.auth.signOut().timeout(_timeout);
    } on Object catch (error) {
      developer.log('서버 로그아웃 실패: ${error.runtimeType}', name: 'sync');
    }
  }
}

/// 버려도 되는 것은 값 오류뿐이다. 모르는 오류는 [UploadFailure.serverProblem]
/// 으로 두어 사용자의 변경을 잃지 않게 한다.
UploadFailure classifyUploadError(Object error) {
  if (isOfflineError(error)) return UploadFailure.retry;
  if (error is AuthException) return UploadFailure.unauthorized;
  if (error is! PostgrestException) return UploadFailure.serverProblem;
  if (error.message == 'not_authenticated') return UploadFailure.accountGone;
  return switch (error.code ?? '') {
    // JWT 만료와 서명 오류
    '401' ||
    'PGRST301' ||
    'PGRST302' ||
    'PGRST303' => UploadFailure.unauthorized,
    '408' || '429' => UploadFailure.retry,
    // Postgres: 잘못된 값, 제약 위반
    final code when _isState(code, ['22', '23']) => UploadFailure.badData,
    // Postgres: 연결 끊김, 교착, 자원 부족, 취소. PostgREST: DB 연결 실패
    final code
        when _isState(code, ['08', '40', '53', '55', '57']) ||
            code.startsWith('PGRST00') =>
      UploadFailure.retry,
    // 본문이 JSON 이 아니면 HTTP 상태 코드가 온다.
    final code when code.length == 3 && code.startsWith('5') =>
      UploadFailure.retry,
    _ => UploadFailure.serverProblem,
  };
}

bool _isState(String code, List<String> classes) =>
    code.length == 5 && classes.contains(code.substring(0, 2));
