import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../tool/check_dev_project.dart';
import 'support/backend.dart';

/// 지어낸 상태 코드와 본문. null 이면 실제 서버로 보낸다.
typedef _Fake = (int, String)? Function(http.BaseRequest request);

/// 고른 요청에만 지어낸 응답을 주어, 서버 설정이 틀린 상황을 만든다.
final class _FaultyClient extends http.BaseClient {
  new(this._fake);

  final _Fake _fake;
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final reply = _fake(request);
    if (reply == null) return await _inner.send(request);
    final (status, body) = reply;
    if (body != _endless) {
      return http.StreamedResponse(Stream.value(utf8.encode(body)), status);
    }
    return http.StreamedResponse(
      Stream.periodic(
        const Duration(milliseconds: 200),
        (_) => utf8.encode('{"token_expires_in":60}\n'),
      ),
      status,
    );
  }

  @override
  void close() => _inner.close();
}

/// 연결 유지용 줄만 끝없이 보내는 응답.
const _endless = 'endless';

typedef _Result = ({bool passed, List<String> failures, String log});

void main() {
  Future<_Result> check({
    _Fake? fake,
    List<String>? emails,
    String mailLooksRight = 'y',
    bool withSync = true,
    Duration syncTimeout = const Duration(seconds: 20),
  }) async {
    final addresses = emails ?? [newEmail(), newEmail()];
    final lines = <String>[];
    final client = _FaultyClient(fake ?? (_) => null);
    addTearDown(client.close);
    // ask 는 기다릴 수 없으므로 메일을 보낸 직후 읽어 둔 코드를 준다.
    final codes = <String, String>{};
    final reading = _MailReadingClient(client, codes);
    try {
      final passed = await DevProjectCheck(
        config: CheckConfig.parse({
          'SUPABASE_URL': const String.fromEnvironment('SUPABASE_URL'),
          'SUPABASE_PUBLISHABLE_KEY': const String.fromEnvironment(
            'SUPABASE_PUBLISHABLE_KEY',
          ),
          if (withSync)
            'POWERSYNC_URL': const String.fromEnvironment('POWERSYNC_URL'),
        }),
        client: reading,
        log: lines.add,
        syncTimeout: syncTimeout,
        mailRetryDelay: const Duration(milliseconds: 500),
        ask: (question) => switch (question) {
          'A 주소:' => addresses[0],
          'C 주소:' => addresses[1],
          'A 메일의 코드:' || 'A 의 두 번째 메일의 코드:' => codes[addresses[0]]!,
          'C 메일의 코드:' => codes[addresses[1]]!,
          _ => mailLooksRight,
        },
      ).run();
      final log = lines.join('\n');
      // 도구가 남기는 줄에는 주소·코드·토큰이 없다.
      for (final secret in [...addresses, ...codes.values, 'eyJ']) {
        expect(log, isNot(contains(secret)));
      }
      return (
        passed: passed,
        failures: [
          for (final line in lines)
            if (line.startsWith('실패  ')) line,
        ],
        log: log,
      );
    } on CheckStopped catch (error) {
      return (passed: false, failures: [error.reason], log: lines.join('\n'));
    }
  }

  test('올바른 서버에서는 모두 통과하고 계정을 지운다', () async {
    final emails = [newEmail(), newEmail()];
    final result = await check(emails: emails);
    expect(result.failures, isEmpty, reason: result.log);
    expect(result.passed, isTrue);
    expect(result.log, contains('점검용 계정 2개 삭제'));

    // 같은 주소로 다시 로그인하면 새 계정이다.
    await requestCode(emails.first);
    final code = (await readMail(emails.first)).code;
    final session = await verifyCode(emails.first, code);
    final token = session.json['access_token']! as String;
    final rows = await send('GET', '/rest/v1/profiles', token: token);
    expect(rows.rows, isEmpty);
  });

  test('동기화 서버를 연결하기 전에도 실행할 수 있다', () async {
    final result = await check(withSync: false);
    expect(result.passed, isTrue, reason: result.log);
    expect(result.log, contains('건너뜀  동기화 서버'));
  });

  // 프로필 권한이 잘못된 서버에서는 쓰고 있는 계정도 0행으로 보인다.
  final servers = <String, _Fake>{
    '올바른 서버': (_) => null,
    '프로필이 안 보이는 서버': (r) =>
        r.method == 'GET' && r.url.query.contains('select=display_name')
        ? (200, '[]')
        : null,
  };
  for (final MapEntry(key: name, value: fake) in servers.entries) {
    test('이미 쓰는 계정은 건드리지 않고 멈춘다: $name', () async {
      final email = newEmail();
      await requestCode(email);
      final session = await verifyCode(email, (await readMail(email)).code);
      final token = session.json['access_token']! as String;
      await send(
        'POST',
        '/rest/v1/rpc/save_profile',
        body: {'name': '실제 사용자'},
        token: token,
      );
      // 처음 확인된 때와 이번 로그인을 구분할 수 있게 시간을 둔다.
      await Future<void>.delayed(const Duration(seconds: 6));

      final result = await check(fake: fake, emails: [newEmail(), email]);
      expect(result.failures.single, contains('이미 이 서버에서 쓰고 있다'));
      expect(result.log, contains('점검용 계정 1개 삭제'));
      final rows = await send('GET', '/rest/v1/profiles', token: token);
      expect('${rows.rows}', contains('실제 사용자'));
    });
  }

  test('secret key 가 들어 있으면 요청을 보내지 않는다', () {
    String legacyKey(String role) =>
        'eyJ.${base64Url.encode(utf8.encode('{"role":"$role"}'))}.x';
    // 한 낱말로 적으면 저장소의 비밀값 검색에 걸린다.
    const secretKey =
        'sb_secret_'
        'x';
    for (final key in [secretKey, legacyKey('service_role'), 'x']) {
      expect(
        () => CheckConfig.parse({
          'SUPABASE_URL': 'https://example.test',
          'SUPABASE_PUBLISHABLE_KEY': key,
        }),
        throwsA(isA<CheckStopped>()),
      );
    }
    CheckConfig.parse({
      'SUPABASE_URL': 'https://example.test',
      'SUPABASE_PUBLISHABLE_KEY': legacyKey('anon'),
    });
  });

  bool isAnonymous(http.BaseRequest r) =>
      !r.headers.containsKey('authorization');

  var syncRequests = 0;
  final faults = <String, (String, _Fake)>{
    '익명 로그인이 켜짐': (
      '익명 로그인 끔',
      (r) => r.url.path.endsWith('/settings')
          ? (
              200,
              '{"disable_signup":false,"mailer_autoconfirm":false,'
                  '"external":{"email":true,"anonymous_users":true}}',
            )
          : null,
    ),
    '로그인 없이 읽힘': (
      '로그인 없이 조회',
      (r) =>
          isAnonymous(r) &&
              r.url.query == 'limit=1' &&
              r.url.path == '/rest/v1/groups'
          ? (200, '[]')
          : null,
    ),
    '로그인 없이 RPC 가 됨': (
      '로그인 없이 RPC',
      (r) => isAnonymous(r) && r.url.path.endsWith('/delete_group')
          ? (200, '')
          : null,
    ),
    '키가 틀려 모두 401': (
      '로그인 없이 조회',
      (r) => r.url.query == 'limit=1' && isAnonymous(r)
          ? (401, '{"message":"Invalid API key"}')
          : null,
    ),
    '함수가 배포되지 않음': (
      '로그인 없이 RPC',
      (r) => isAnonymous(r) && r.url.path.endsWith('/apply_shopping_changes')
          ? (404, '{"code":"PGRST202"}')
          : null,
    ),
    'GraphQL 스키마만 노출됨': (
      'GraphQL 닫힘',
      (r) => r.headers.containsKey('accept-profile')
          ? (404, '{"code":"PGRST205"}')
          : null,
    ),
    '다른 그룹에 항목을 올릴 수 있음': (
      'C 가 A 의 그룹에',
      (r) =>
          r is http.Request &&
              r.body.contains('침입') &&
              r.url.path.endsWith('/apply_shopping_changes')
          ? (200, '[{"status":"applied"}]')
          : null,
    ),
    '다른 그룹에 지출을 올릴 수 있음': (
      'C 가 A 의 그룹에',
      (r) =>
          r is http.Request &&
              r.body.contains('침입') &&
              r.url.path.endsWith('/apply_ledger_changes')
          ? (200, '[{"status":"applied"}]')
          : null,
    ),
    '가계부 테이블이 읽힘': (
      '로그인 후 초대·항목 테이블 조회',
      (r) =>
          !isAnonymous(r) &&
              r.url.path == '/rest/v1/ledger_entries' &&
              r.method == 'GET'
          ? (200, '[]')
          : null,
    ),
    '동기화가 끝나지 않음': (
      'A 가 자기 그룹',
      (r) {
        if (!r.url.path.endsWith('/sync/stream')) return null;
        final token = r.headers['authorization']!;
        // 첫 두 요청(틀린 토큰)은 그대로 두고 A 의 요청만 멈추게 한다.
        if (token == 'Token x') syncRequests = 0;
        return ++syncRequests == 3 ? (200, _endless) : null;
      },
    ),
    'GraphQL 이 열림': (
      'GraphQL 닫힘',
      (r) => r.url.path == '/graphql/v1' ? (200, '{"data":{}}') : null,
    ),
    '다른 그룹이 읽힘': (
      'C 에게 A 의 행 0',
      (r) =>
          !isAnonymous(r) &&
              r.method == 'GET' &&
              r.url.path == '/rest/v1/group_members'
          ? (200, '[{}]')
          : null,
    ),
    '직접 쓰기가 됨': (
      'C 의 직접 쓰기',
      (r) => r.method == 'PATCH' && r.url.path == '/rest/v1/groups'
          ? (200, '')
          : null,
    ),
    '동기화가 토큰을 확인하지 않음': (
      '위조한 토큰을 거부',
      (r) => r.headers['authorization'] == 'Token x'
          ? (200, '{"checkpoint_complete":{}}\n')
          : null,
    ),
  };
  for (final MapEntry(key: name, value: (expected, fake)) in faults.entries) {
    test('찾아낸다: $name', () async {
      final result = await check(
        fake: fake,
        syncTimeout: Duration(seconds: name == '동기화가 끝나지 않음' ? 2 : 20),
      );
      expect(result.passed, isFalse);
      expect(result.failures.single, contains(expected), reason: result.log);
      expect(
        result.log,
        anyOf(contains('점검용 계정 2개 삭제'), contains('계정을 만들지 않고')),
      );
    });
  }

  test('찾아낸다: 동기화에 다른 그룹이 섞임', () async {
    // C 의 요청에도 A 의 토큰을 실어 A 의 데이터를 받게 한다.
    // 앞의 두 요청은 틀린 토큰 확인이다.
    String? first;
    var requests = 0;
    final result = await check(
      syncTimeout: const Duration(seconds: 3),
      fake: (r) {
        final token = r.headers['authorization'];
        if (r.url.path.endsWith('/sync/stream') && ++requests > 2) {
          r.headers['authorization'] = first ??= token!;
        }
        return null;
      },
    );
    expect(result.failures.single, contains('C 는 자기 그룹만'));
    expect(result.log, contains('점검용 계정 2개 삭제'));
  });

  test('로그인 뒤에 연결이 끊겨도 계정을 지운다', () async {
    final result = await check(
      fake: (r) =>
          r.headers.containsKey('authorization') &&
              r.url.path == '/rest/v1/group_members'
          ? throw http.ClientException('끊김')
          : null,
    );
    expect(result.failures, ['서버에 연결할 수 없다']);
    expect(result.log, contains('통과  점검용 계정 2개 삭제'));
  });

  test('계정을 지우지 못하면 알리고, 다시 실행하면 지운다', () async {
    final emails = [newEmail(), newEmail()];
    final broken = await check(
      emails: emails,
      fake: (r) {
        if (isAnonymous(r)) return null;
        if (r.url.path.endsWith('/delete_account')) return (500, '');
        if (r.url.path != '/rest/v1/group_members') return null;
        throw http.ClientException('끊김');
      },
    );
    expect(broken.log, contains('실패  점검용 계정 2개 삭제'));

    // 같은 주소로는 1분에 한 번만 보낼 수 있어, 메일을 두 번 받는 A 는 새 주소를 쓴다.
    final again = await check(emails: [newEmail(), emails.last]);
    expect(again.failures, isEmpty, reason: again.log);
    expect(again.log, contains('끊긴 실행이 남긴 계정을 지우고'));
  });

  test('찾아낸다: 메일에 링크가 있음', () async {
    final result = await check(mailLooksRight: 'n');
    expect(result.failures, hasLength(3));
    expect(result.log, contains('점검용 계정 2개 삭제'));
  });
}

/// 코드 메일을 보낸 직후 메일함에서 코드를 읽어 둔다.
final class _MailReadingClient extends http.BaseClient {
  new(this._inner, this._codes);

  final http.Client _inner;
  final Map<String, String> _codes;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    if (request is http.Request && request.url.path.endsWith('/otp')) {
      final email =
          (jsonDecode(request.body) as Map<String, Object?>)['email']!
              as String;
      if (response.statusCode == 200) {
        // 같은 주소로 다시 보내면 새 메일이 올 때까지 기다린다.
        final previous = _codes[email];
        do {
          _codes[email] = (await readMail(email)).code;
        } while (_codes[email] == previous);
      }
    }
    return response;
  }
}
