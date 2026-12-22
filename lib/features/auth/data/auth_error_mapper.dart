import 'package:nest/core/backend/offline_error.dart';
import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 라이브러리 오류를 화면이 구분하는 종류로 바꾼다. 원래 메시지에는 이메일이
/// 섞일 수 있어 넘기지 않는다.
AuthFailureException toAuthFailure(Object error) =>
    AuthFailureException(switch (error) {
      AuthFailureException(:final failure) => failure,
      _ when isOfflineError(error) => AuthFailure.offline,
      AuthException(code: 'otp_expired') => AuthFailure.invalidCode,
      AuthException(statusCode: '429') => AuthFailure.rateLimited,
      _ => AuthFailure.unknown,
    });
