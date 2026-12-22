import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/backend/secure_session_storage.dart';

void main() {
  late Directory directory;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    directory = Directory.systemTemp.createTempSync('nest_session');
    addTearDown(() => directory.deleteSync(recursive: true));
  });

  Future<SecureSessionStorage> open({
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) async {
    final session = SecureSessionStorage(
      directory: directory,
      storage: storage,
      timeout: const Duration(milliseconds: 50),
    );
    await session.initialize();
    return session;
  }

  test('앱을 다시 켜도 세션이 남고, 지우면 사라진다', () async {
    await (await open()).persistSession('세션');

    final reopened = await open();
    expect(await reopened.accessToken(), '세션');

    await reopened.removePersistedSession();
    expect(await reopened.hasAccessToken(), isFalse);
  });

  test('세션은 앱 폴더의 파일에 남지 않는다', () async {
    await (await open()).persistSession('비밀-세션');

    final contents = [
      for (final file in directory.listSync().whereType<File>())
        file.readAsStringSync(),
    ];
    expect(contents, hasLength(1));
    expect(contents.single, isNot(contains('비밀-세션')));
  });

  test('다시 설치하면 이전 세션을 쓰지 않고 지운다', () async {
    await (await open()).persistSession('이전 세션');
    directory.listSync().forEach((file) => file.deleteSync());

    expect(await (await open()).hasAccessToken(), isFalse);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
  });

  test('지우기에 실패해도 다음 실행에 다시 로그인되지 않는다', () async {
    final session = await open(
      storage: const _BrokenStorage(failsDelete: true),
    );
    await session.persistSession('세션');
    await session.removePersistedSession();

    expect(await session.hasAccessToken(), isFalse);
    expect(await (await open()).hasAccessToken(), isFalse);
  });

  test('저장 실패는 던지지 않고, 응답이 없으면 읽기가 끝난다', () async {
    final session = await open(
      storage: const _BrokenStorage(failsWrite: true, hangsRead: true),
    );

    await session.persistSession('세션');
    await expectLater(session.accessToken(), throwsA(isA<TimeoutException>()));
  });
}

/// 일부 동작이 실패하거나 멈추는 저장소.
final class _BrokenStorage extends FlutterSecureStorage {
  const new({
    this.failsWrite = false,
    this.failsDelete = false,
    this.hangsRead = false,
  });

  final bool failsWrite;
  final bool failsDelete;
  final bool hangsRead;

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failsWrite) throw Exception('쓰기 실패');
    await super.write(key: key, value: value);
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failsDelete) throw Exception('삭제 실패');
    await super.delete(key: key);
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) => hangsRead ? Completer<String?>().future : super.read(key: key);
}
