import 'dart:convert';
import 'dart:io';

import 'backend.dart';

const _syncUrl = String.fromEnvironment('POWERSYNC_URL');

/// 동기화 서버가 내려 준 행. 테이블 이름 → id → 값.
typedef SyncedRows = Map<String, Map<String, Map<String, Object?>>>;

final class SyncDenied implements Exception {
  const new(this.status);

  final int status;
}

/// 앱과 SDK 를 거치지 않고 동기화 서버에 직접 요청해, 첫 동기화에서 받은 행을
/// 모두 돌려준다. [parameters] 와 [streams] 는 공격자가 지어낼 수 있는 값이다.
Future<SyncedRows> pullAll(
  String? token, {
  Map<String, Object?> parameters = const {},
  List<Map<String, Object?>> streams = const [],
}) async {
  final uri = Uri.parse('$_syncUrl/sync/stream');
  if (uri.host != '127.0.0.1' && uri.host != 'localhost') {
    throw StateError('로컬 PowerSync 에서만 실행할 수 있다');
  }
  final client = HttpClient();
  try {
    final request = await client.postUrl(uri);
    request.headers.contentType = ContentType.json;
    if (token != null) request.headers.set('Authorization', 'Token $token');
    request.write(
      jsonEncode({
        'buckets': <Object>[],
        'include_checksum': true,
        'raw_data': true,
        'client_id': newUuid(),
        'parameters': parameters,
        'streams': {'include_defaults': true, 'subscriptions': streams},
      }),
    );
    final response = await request.close();
    if (response.statusCode != 200) throw SyncDenied(response.statusCode);

    final rows = <String, Map<String, Map<String, Object?>>>{};
    final lines = response
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(const Duration(seconds: 10));
    await for (final line in lines) {
      final message = jsonDecode(line) as Map<String, Object?>;
      if (message['data'] case {'data': final List<Object?> operations}) {
        for (final operation in operations.cast<Map<String, Object?>>()) {
          final table = rows.putIfAbsent(
            operation['object_type'] as String? ?? '',
            () => {},
          );
          final id = operation['object_id'] as String? ?? '';
          if (operation['op'] == 'PUT') {
            table[id] = jsonDecode(
              operation['data']! as String,
            ) as Map<String, Object?>;
          } else {
            table.remove(id);
          }
        }
      }
      if (message.containsKey('checkpoint_complete')) return rows;
    }
    throw StateError('동기화가 끝나기 전에 연결이 닫혔다');
  } finally {
    client.close(force: true);
  }
}

/// 복제가 따라올 때까지 [accept] 가 참이 되기를 기다린다.
Future<SyncedRows> pullUntil(
  String token,
  bool Function(SyncedRows rows) accept,
) async {
  final watch = Stopwatch()..start();
  while (true) {
    final rows = await pullAll(token);
    if (accept(rows)) return rows;
    if (watch.elapsed > const Duration(seconds: 10)) {
      throw StateError('10초 안에 기대한 상태가 되지 않았다: ${rows.keys}');
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}
