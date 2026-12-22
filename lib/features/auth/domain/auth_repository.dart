import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/auth/domain/email_address.dart';

enum AuthFailure { offline, invalidCode, rateLimited, unknown }

final class AuthFailureException implements Exception {
  const new(this.failure);

  final AuthFailure failure;

  @override
  String toString() => 'AuthFailureException(${failure.name})';
}

/// 명령은 모두 온라인에서만 되고, 실패하면 [AuthFailureException] 을 던진다.
/// 예외: [signOut] 은 오프라인에서도 된다.
abstract interface class AuthRepository {
  Stream<AuthStatus> watchStatus();

  /// 로컬에 저장된 내 이름. 아직 없으면 null.
  Stream<String?> watchDisplayName();

  Future<void> sendCode(EmailAddress email);

  Future<void> verifyCode(EmailAddress email, String code);

  /// 서버의 내 이름을 로컬에 반영한다.
  Future<void> refreshProfile();

  Future<void> saveDisplayName(DisplayName name);

  /// 이 기기의 세션과 서버 사본을 지운다. 장보기 목록은 남는다.
  Future<void> signOut();

  Future<void> deleteAccount();
}
