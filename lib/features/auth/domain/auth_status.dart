import 'package:freezed_annotation/freezed_annotation.dart';

part 'auth_status.freezed.dart';

@freezed
sealed class AuthStatus with _$AuthStatus {
  /// 서버 설정이 없는 빌드.
  const factory unavailable() = AuthUnavailable;

  /// [expired] 이면 사용자가 로그아웃한 것이 아니라 서버가 세션을 거부했다.
  const factory signedOut({@Default(false) bool expired}) = SignedOut;

  const factory signedIn({required String userId, required String email}) =
      SignedIn;
}
