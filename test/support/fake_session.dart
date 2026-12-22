import 'dart:convert';

/// 서명이 가짜인 세션 JSON. 앱은 서명을 확인하지 않는다.
String fakeSession(
  String userId, {
  Duration validFor = const Duration(hours: 1),
}) {
  final expiresAt = DateTime.now().add(validFor).millisecondsSinceEpoch ~/ 1000;
  String part(Map<String, Object?> value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final token = [
    part({'alg': 'HS256', 'typ': 'JWT'}),
    part({'sub': userId, 'exp': expiresAt, 'role': 'authenticated'}),
    'c2lnbmF0dXJl',
  ].join('.');
  return jsonEncode({
    'access_token': token,
    'refresh_token': 'refresh-$userId',
    'token_type': 'bearer',
    'expires_in': validFor.inSeconds,
    'expires_at': expiresAt,
    'user': {
      'id': userId,
      'email': '$userId@example.test',
      'aud': 'authenticated',
      'created_at': '2026-12-22T00:00:00Z',
      'app_metadata': <String, Object?>{},
      'user_metadata': <String, Object?>{},
    },
  });
}
