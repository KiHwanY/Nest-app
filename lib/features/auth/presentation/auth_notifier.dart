import 'dart:async';
import 'dart:developer' as developer;

import 'package:nest/core/backend/backend_client.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/auth/domain/email_address.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_notifier.g.dart';

/// 상태는 로그인 상태 스트림으로만 바뀐다. 명령은 실패한 이유를 돌려주고,
/// 성공하면 null 이다.
@Riverpod(retry: noRetry)
class AuthNotifier extends _$AuthNotifier {
  @override
  Stream<AuthStatus> build() async* {
    final repository = await ref.watch(authRepositoryProvider.future);
    yield* repository.watchStatus();
  }

  Future<AuthFailure?> sendCode(EmailAddress email) =>
      _run((repository) => repository.sendCode(email));

  Future<AuthFailure?> verifyCode(EmailAddress email, String code) =>
      _run((repository) => repository.verifyCode(email, code));

  Future<AuthFailure?> saveDisplayName(DisplayName name) =>
      _run((repository) => repository.saveDisplayName(name));

  /// `unsent` 가 0 보다 크면 보내지 못한 변경이 남아 로그아웃하지 않았다.
  Future<({int unsent, AuthFailure? failure})> signOut({
    bool discardPending = false,
  }) async {
    var unsent = 0;
    final failure = await _run((repository) async {
      unsent = await repository.signOut(discardPending: discardPending);
    });
    return (unsent: unsent, failure: failure);
  }

  Future<AuthFailure?> deleteAccount() =>
      _run((repository) => repository.deleteAccount());

  /// 서버 연결 준비부터 다시 한다.
  void retry() {
    ref
      ..invalidate(backendClientProvider)
      ..invalidateSelf();
  }

  Future<AuthFailure?> _run(
    Future<void> Function(AuthRepository repository) command,
  ) async {
    try {
      await command(await ref.read(authRepositoryProvider.future));
      return null;
    } on AuthFailureException catch (error) {
      return error.failure;
    } on Object catch (error) {
      developer.log('계정 명령 실패: ${error.runtimeType}', name: 'auth');
      return AuthFailure.unknown;
    }
  }
}

/// 로컬에 저장된 내 이름.
@Riverpod(retry: noRetry)
Stream<String?> displayName(Ref ref) async* {
  final repository = await ref.watch(authRepositoryProvider.future);
  yield* repository.watchDisplayName();
}

@riverpod
String? signedInUserId(Ref ref) => switch (ref.watch(authProvider).value) {
  SignedIn(:final userId) => userId,
  _ => null,
};

/// 로그인한 사용자가 바뀔 때마다 서버의 이름을 로컬에 반영한다. 결과는
/// [displayName] 으로만 전달된다.
@Riverpod(retry: noRetry)
Future<void> profileRefresh(Ref ref) async {
  if (ref.watch(signedInUserIdProvider) == null) return;
  final repository = await ref.watch(authRepositoryProvider.future);
  await repository.refreshProfile();
}
