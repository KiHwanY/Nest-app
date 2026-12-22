import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// 로그인 세션을 iOS Keychain / Android 보안 저장소에 둔다.
///
/// 앱을 지워도 Keychain 항목은 남을 수 있다. 앱 폴더에 둔 설치 id 를 저장 키에
/// 섞어, 다시 설치하면 이전 세션을 쓰지 않는다.
final class SecureSessionStorage extends LocalStorage {
  new({
    required this._directory,
    this._storage = const FlutterSecureStorage(
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
    this._timeout = const Duration(seconds: 5),
  });

  final Directory _directory;
  final FlutterSecureStorage _storage;
  final Duration _timeout;
  late String _key;

  File get _installIdFile => File(p.join(_directory.path, 'install_id'));

  @override
  Future<void> initialize() async {
    if (_installIdFile.existsSync()) {
      _key = _keyFor(await _installIdFile.readAsString());
      return;
    }
    await _startNewInstall();
    try {
      await _storage.deleteAll().timeout(_timeout);
    } on Object catch (error) {
      // 저장 키가 달라졌으므로 남아 있어도 쓰이지 않는다.
      _log('이전 세션 정리 실패', error);
    }
  }

  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;

  @override
  Future<String?> accessToken() => _storage.read(key: _key).timeout(_timeout);

  /// 호출하는 쪽이 결과를 기다리지 않으므로 오류를 던지지 않는다. 저장하지
  /// 못하면 앱을 다시 켤 때 로그인이 필요할 뿐이다.
  @override
  Future<void> persistSession(String persistSessionString) async {
    try {
      await _storage
          .write(key: _key, value: persistSessionString)
          .timeout(_timeout);
    } on Object catch (error) {
      _log('세션 저장 실패', error);
    }
  }

  @override
  Future<void> removePersistedSession() async {
    try {
      await _storage.delete(key: _key).timeout(_timeout);
    } on Object catch (error) {
      _log('세션 삭제 실패', error);
      // 지우지 못한 세션으로 다음에 다시 로그인되지 않도록 저장 키를 바꾼다.
      await _startNewInstall();
    }
  }

  Future<void> _startNewInstall() async {
    final id = const Uuid().v4();
    await _directory.create(recursive: true);
    await _installIdFile.writeAsString(id, flush: true);
    _key = _keyFor(id);
  }

  static String _keyFor(String installId) => 'session.$installId';

  static void _log(String message, Object error) =>
      developer.log('$message: ${error.runtimeType}', name: 'auth');
}
