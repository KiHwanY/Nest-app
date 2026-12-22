/// 서버 접속 정보. publishable key 는 공개돼도 되는 값이고, 데이터는 서버의
/// 권한 규칙이 지킨다. secret key 는 앱에 절대 넣지 않는다.
final class BackendConfig {
  const new({required this.url, required this.publishableKey});

  final Uri url;
  final String publishableKey;

  /// `--dart-define-from-file` 로 받은 값. 없으면 null 이고, 이때 앱은 로그인
  /// 없이 동작한다.
  static BackendConfig? fromEnvironment() => parse(
    url: const String.fromEnvironment('SUPABASE_URL'),
    publishableKey: const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
  );

  static BackendConfig? parse({
    required String url,
    required String publishableKey,
  }) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasAuthority || publishableKey.isEmpty) return null;
    if (publishableKey.startsWith('sb_secret_')) {
      throw ArgumentError('secret key 는 앱에 넣을 수 없다');
    }
    return BackendConfig(url: uri, publishableKey: publishableKey);
  }
}
