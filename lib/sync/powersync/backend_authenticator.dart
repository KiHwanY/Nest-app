import 'package:nest/sync/sync_backend.dart';
import 'package:powersync/powersync.dart';

/// 토큰이 거부되면 다음 요청에서 새 토큰을 받는다.
final class BackendAuthenticator implements Authenticator {
  new(this._backend);

  final SyncBackend _backend;
  bool _isRejected = false;

  @override
  void invalidateCredentials() => _isRejected = true;

  @override
  Future<String> resolveCredentials(Future<void> _) async {
    final token = await _backend.accessToken(refresh: _isRejected);
    _isRejected = false;
    return token;
  }
}
