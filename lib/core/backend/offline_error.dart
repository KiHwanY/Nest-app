import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

/// 서버에 닿지 못해 결과를 모르는 오류인지.
bool isOfflineError(Object error) => switch (error) {
  TimeoutException() || SocketException() || ClientException() => true,
  // 상태 코드가 없으면 서버에 닿지 못한 것이다.
  AuthRetryableFetchException(statusCode: null) => true,
  _ => false,
};
