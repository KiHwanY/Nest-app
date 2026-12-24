import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math';

import 'package:nest/core/backend/backend_client.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/features/auth/data/auth_error_mapper.dart';
import 'package:nest/features/auth/data/unavailable_auth_repository.dart';
import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/auth/domain/email_address.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'supabase_auth_repository.g.dart';

final class SupabaseAuthRepository implements AuthRepository {
  new(
    this._client,
    this._database, {
    this._timeout = _defaultTimeout,
    this._flushTimeout = _defaultFlushTimeout,
  }) : _status = _toStatus(_client.auth.currentSession, null) {
    _subscription = _client.auth.onAuthStateChange.listen(
      (state) => _update(_toStatus(state.session, state.signOutReason)),
      // 오프라인에서 토큰 갱신이 실패해도 오류가 온다. 세션은 그대로다.
      onError: (Object _) {},
    );
    if (_status is SignedOut) _clearCacheWhenHidden();
  }

  static const _defaultTimeout = Duration(seconds: 10);
  static const _defaultFlushTimeout = Duration(seconds: 5);

  final SupabaseClient _client;
  final AppDatabase _database;
  final Duration _timeout;
  final Duration _flushTimeout;
  final StreamController<AuthStatus> _changes = StreamController.broadcast();
  late final StreamSubscription<AuthState> _subscription;
  StreamSubscription<SyncState>? _hiding;
  AuthStatus _status;

  String? get _userId => _client.auth.currentUser?.id;

  Future<void> dispose() async {
    await _subscription.cancel();
    await _hiding?.cancel();
    await _changes.close();
  }

  void _update(AuthStatus status) {
    if (status == _status) return;
    _status = status;
    _changes.add(status);
    // 서버가 세션을 거부해 로그아웃된 경우에도 서버 사본을 지운다.
    if (status is SignedOut) _clearCacheWhenHidden();
  }

  /// 구독하면 현재 상태를 바로 받는다.
  @override
  Stream<AuthStatus> watchStatus() => Stream.multi((listener) {
    listener.add(_status);
    final subscription = _changes.stream.listen(
      listener.add,
      onDone: listener.close,
    );
    listener.onCancel = subscription.cancel;
  });

  /// 로그아웃하면 캐시를 비우므로 로그인 상태를 따로 볼 필요가 없다.
  @override
  Stream<String?> watchDisplayName() {
    final query = _database.select(_database.cachedProfiles)
      ..where((t) => t.displayName.isNotNull());
    return query.watch().map((rows) {
      final id = _userId;
      for (final row in rows) {
        if (row.id == id) return row.displayName;
      }
      return null;
    }).distinct();
  }

  @override
  Future<void> sendCode(EmailAddress email) =>
      _online(() => _client.auth.signInWithOtp(email: email.value));

  @override
  Future<void> verifyCode(EmailAddress email, String code) => _online(
    () => _client.auth.verifyOTP(
      email: email.value,
      token: code,
      type: OtpType.email,
    ),
  );

  @override
  Future<void> refreshProfile() async {
    final id = _userId;
    if (id == null) return;
    final row = await _online(
      () => _client
          .from('profiles')
          .select('display_name, deleted_at')
          .eq('id', id)
          .maybeSingle()
          // 기본 재시도를 기다리면 오프라인 안내가 몇 초 늦어진다.
          .retry(enabled: false),
    );
    // 기다리는 사이에 다른 계정으로 바꿨으면 버린다.
    if (_userId != id) return;
    if (row case {'deleted_at': final String _}) return await _leaveDeleted();
    if (row case {'display_name': final String name}) await _cache(id, name);
  }

  @override
  Future<void> saveDisplayName(DisplayName name) async {
    final id = _userId;
    await _rpc('save_profile', {'name': name.value});
    // 화면은 로컬만 읽는다. 저장한 값은 서버가 받아들인 값과 같다.
    if (id != null) await _cache(id, name.value);
  }

  @override
  Future<int> signOut({bool discardPending = false}) async {
    final sync = _database.sync;
    if (!discardPending && await sync.pendingRecords() > 0) {
      await sync.flush(_flushTimeout);
    }
    // 세션보다 먼저 비운다. 중간에 꺼져도 로그인한 채라 다시 받으면 된다.
    final isCleared = await _endSync(
      discardPending ? UnsentPolicy.discard : UnsentPolicy.abort,
    );
    if (!isCleared) return max(1, await sync.pendingRecords());
    await _removeSession();
    await _clearCache();
    return 0;
  }

  /// 서버에서 사라진 계정의 것은 보낼 곳도, 다시 볼 사람도 없다.
  Future<void> _leaveDeleted() async {
    await _endSync(UnsentPolicy.discard, forgetRejections: true);
    await _removeSession();
    await _clearCache();
  }

  /// 로컬 DB 문제로 비우지 못해도 로그아웃은 되어야 한다. 남은 데이터는 동기화
  /// 계층이 세션이 끝난 것을 보고 숨긴 뒤 비운다.
  Future<bool> _endSync(
    UnsentPolicy unsent, {
    bool forgetRejections = false,
  }) async {
    try {
      return await _database.sync.endSession(
        unsent: unsent,
        forgetRejections: forgetRejections,
      );
    } on Object catch (error) {
      developer.log('동기화 정리 실패: ${error.runtimeType}', name: 'auth');
      return true;
    }
  }

  Future<void> _removeSession() async {
    try {
      // 기기의 세션을 먼저 지우고 서버에 알린다. 서버에 닿지 않아도 된다.
      await _client.auth.signOut().timeout(_timeout);
    } on Object catch (error) {
      developer.log('서버 로그아웃 실패: ${error.runtimeType}', name: 'auth');
    }
  }

  @override
  Future<void> deleteAccount() async {
    await _rpc('delete_account');
    await _leaveDeleted();
  }

  Future<void> _rpc(String name, [Map<String, Object?>? params]) async {
    final id = _userId;
    try {
      await _client.rpc<void>(name, params: params).timeout(_timeout);
    } on PostgrestException catch (error) {
      // 이 계정은 이미 지워졌다. 삭제 응답을 받지 못해 다시 시도한 경우도 같다.
      if (error.message == 'not_authenticated') {
        if (name == 'delete_account') return;
        // 보내지 못한 변경은 버리지 않고 동기화 계층이 보관한다.
        if (_userId == id) await _removeSession();
      }
      throw toAuthFailure(error);
    } on Object catch (error) {
      throw toAuthFailure(error);
    }
  }

  Future<T> _online<T>(Future<T> Function() request) async {
    try {
      return await request().timeout(_timeout);
    } on Object catch (error) {
      throw toAuthFailure(error);
    }
  }

  Future<void> _cache(String id, String name) =>
      _database.transaction(() async {
        // 응답을 기다리는 사이에 로그아웃했거나 다른 계정으로 바꿨으면 버린다.
        if (_userId != id) return;
        await _database.delete(_database.cachedProfiles).go();
        await _database
            .into(_database.cachedProfiles)
            .insert(CachedProfilesCompanion.insert(id: id, displayName: name));
      });

  /// 동기화 데이터가 아직 보이는데 고른 목록을 먼저 지우면, 화면이 다른 그룹으로
  /// 넘어간다. 동기화 계층이 데이터를 숨길 때까지 기다린다.
  void _clearCacheWhenHidden() {
    unawaited(_hiding?.cancel());
    _hiding = _database.sync.watchState().listen((state) {
      if (state.ownerId != null && !state.isSuspended) return;
      unawaited(_hiding?.cancel());
      unawaited(_clearCache());
    }, onError: (Object _) {});
  }

  Future<void> _clearCache() async {
    try {
      await _database.transaction(() async {
        if (_userId != null) return;
        // 그룹 화면을 연 적이 없으면 그룹 저장소가 없으므로 여기서 모두 비운다.
        await _database.clearServerCache();
      });
    } on Object catch (error) {
      developer.log('캐시 정리 실패: ${error.runtimeType}', name: 'auth');
    }
  }

  static AuthStatus _toStatus(Session? session, SignOutReason? reason) {
    if (session == null) {
      return AuthStatus.signedOut(
        expired: reason != null && reason != SignOutReason.userInitiated,
      );
    }
    return AuthStatus.signedIn(
      userId: session.user.id,
      email: session.user.email ?? '',
    );
  }
}

@Riverpod(keepAlive: true, retry: noRetry)
Future<AuthRepository> authRepository(Ref ref) async {
  final client = await ref.watch(backendClientProvider.future);
  if (client == null) return const UnavailableAuthRepository();
  final database = await ref.watch(appDatabaseProvider.future);
  final repository = SupabaseAuthRepository(client, database);
  if (!ref.mounted) {
    await repository.dispose();
    throw StateError('여는 중에 provider 가 정리됨');
  }
  ref.onDispose(repository.dispose);
  return repository;
}
