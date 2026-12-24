import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/auth/domain/email_address.dart';

/// 서버 설정 없이 만든 빌드에서 쓴다. 화면이 명령을 보여 주지 않는다.
final class UnavailableAuthRepository implements AuthRepository {
  const new();

  static const _failure = AuthFailureException(AuthFailure.unknown);

  @override
  Stream<AuthStatus> watchStatus() =>
      Stream.value(const AuthStatus.unavailable());

  @override
  Stream<String?> watchDisplayName() => Stream.value(null);

  @override
  Future<void> sendCode(EmailAddress email) async => throw _failure;

  @override
  Future<void> verifyCode(EmailAddress email, String code) async =>
      throw _failure;

  @override
  Future<void> refreshProfile() async => throw _failure;

  @override
  Future<void> saveDisplayName(DisplayName name) async => throw _failure;

  @override
  Future<int> signOut({bool discardPending = false}) async => throw _failure;

  @override
  Future<void> deleteAccount() async => throw _failure;
}
