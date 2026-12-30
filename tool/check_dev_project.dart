import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:nest/core/backend/backend_config.dart';
import 'package:uuid/uuid.dart';

/// 개발 서버의 설정·권한·메일을 앱을 거치지 않고 확인한다(stage-2 의 AC27).
///
/// `dart run tool/check_dev_project.dart dart_defines.dev.json`
///
/// 계정 2개를 만들고 끝나면 지운다. 권한이 잘못돼 있어도 다른 사람의 데이터를
/// 건드리지 않도록, 쓰기 시도는 이 도구가 만든 행만 대상으로 한다.
Future<void> main(List<String> arguments) async {
  if (arguments.length != 1) {
    stderr.writeln('사용법: dart run tool/check_dev_project.dart <설정 파일>');
    exitCode = 64;
    return;
  }
  final client = http.Client();
  try {
    final passed = await DevProjectCheck(
      config: await _readConfig(arguments.single),
      client: client,
      log: stdout.writeln,
      ask: (question) {
        stdout.write('$question ');
        final answer = stdin.readLineSync();
        if (answer == null) throw const CheckStopped('입력이 끝났다');
        return answer;
      },
    ).run();
    exitCode = passed ? 0 : 1;
  } on CheckStopped catch (error) {
    stderr.writeln('중단: ${error.reason}');
    exitCode = 1;
  } finally {
    client.close();
  }
}

Future<CheckConfig> _readConfig(String path) async {
  final Object? values;
  try {
    values = jsonDecode(await File(path).readAsString());
  } on FileSystemException {
    throw CheckStopped('$path 를 읽을 수 없다');
  } on FormatException {
    // 오류 내용에는 파일의 값이 섞여 나올 수 있어 옮기지 않는다.
    throw CheckStopped('$path 가 올바른 JSON 이 아니다');
  }
  if (values is! Map<String, Object?>) {
    throw CheckStopped('$path 에 설정 값이 없다');
  }
  return CheckConfig.parse(values);
}

/// 더 진행할 수 없어 멈춘 이유.
final class CheckStopped implements Exception {
  const new(this.reason);

  final String reason;
}

final class CheckConfig {
  const new({required this.url, required this.key, this.syncUrl});

  factory parse(Map<String, Object?> values) {
    String read(String name) => values[name] as String? ?? '';
    final syncUrl = read('POWERSYNC_URL');
    final key = read('SUPABASE_PUBLISHABLE_KEY');
    if (!_isPublicKey(key)) {
      throw const CheckStopped(
        'SUPABASE_PUBLISHABLE_KEY 가 publishable key 가 아니다. '
        'secret key 를 넣었다면 파일에서 지우고 새로 발급해야 한다',
      );
    }
    final config = BackendConfig.parse(
      url: read('SUPABASE_URL'),
      publishableKey: key,
      // PowerSync 는 메일과 권한을 확인한 뒤에 연결하므로 비어 있어도 된다.
      syncUrl: syncUrl.isEmpty ? 'https://unused.invalid' : syncUrl,
    );
    if (config == null) {
      throw const CheckStopped(
        'SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, POWERSYNC_URL 을 확인해야 한다',
      );
    }
    return CheckConfig(
      url: config.url,
      key: config.publishableKey,
      syncUrl: syncUrl.isEmpty ? null : config.syncUrl,
    );
  }

  /// 이전 형식의 키는 모양이 같아서 안에 적힌 역할까지 본다.
  static bool _isPublicKey(String key) =>
      key.startsWith('sb_publishable_') ||
      _decodePart(key, 1)?['role'] == 'anon';

  final Uri url;
  final String key;
  final Uri? syncUrl;
}

/// JWT 의 [index] 번째 부분. JWT 가 아니면 null.
Map<String, Object?>? _decodePart(String token, int index) {
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final text = utf8.decode(
      base64Url.decode(base64Url.normalize(parts[index])),
    );
    return jsonDecode(text) as Map<String, Object?>;
  } on FormatException {
    return null;
  }
}

/// 점검용으로 만든 장보기 항목과 지출의 id.
typedef _Rows = ({String item, String entry});

typedef _Pulled = ({int status, String text, bool complete});

final class _Reply {
  const new(this.status, this.body);

  final int status;
  final Object? body;

  bool get isOk => status >= 200 && status < 300;

  Object? operator [](String name) => switch (body) {
    final Map<String, Object?> json => json[name],
    _ => null,
  };

  List<Object?>? get rows => isOk && body is List ? body! as List : null;

  /// 권한이 없어 거부됐는지. 상태만 보면 틀린 API key 의 401 도 통과한다.
  bool get isDenied =>
      (status == 401 || status == 403) && this['code'] == '42501';

  /// 데이터가 섞이지 않는 짧은 설명.
  @override
  String toString() =>
      ['$status', ?this['code'], ?this['error_code']].join(' ');
}

final class _Account {
  const new({required this.id, required this.token, required this.groupId});

  final String id;
  final String token;
  final String groupId;
}

final class DevProjectCheck {
  new({
    required this.config,
    required this.client,
    required this.log,
    required this.ask,
    this.syncTimeout = const Duration(seconds: 30),
    this.mailRetryDelay = const Duration(seconds: 10),
  });

  /// 중간에 끊긴 실행이 남긴 계정을 다음 실행이 알아보고 지우는 표시.
  static const accountName = '점검용 계정';

  final CheckConfig config;
  final http.Client client;
  final void Function(String line) log;
  final String Function(String question) ask;
  final Duration syncTimeout;
  final Duration mailRetryDelay;

  static const _sendTimeout = Duration(seconds: 30);

  int _failures = 0;

  String _newId() => const Uuid().v7();

  /// 모두 통과하면 참.
  Future<bool> run() async {
    log('대상: ${config.url.host}');
    try {
      await _checkSettings();
      await _checkAnonymous();
      await _checkGraphql();
      if (_failures > 0) {
        log('로그인 전 항목이 실패해 계정을 만들지 않고 멈춘다.');
      } else {
        await _checkAccounts();
      }
    } on http.ClientException {
      throw const CheckStopped('서버에 연결할 수 없다');
    } on SocketException {
      throw const CheckStopped('서버에 연결할 수 없다');
    } on TimeoutException {
      throw const CheckStopped('서버가 제시간에 응답하지 않는다');
    }
    final skipped = config.syncUrl == null ? ' (동기화 서버는 확인하지 않음)' : '';
    log(_failures == 0 ? '모두 통과$skipped' : '실패 $_failures개$skipped');
    return _failures == 0;
  }

  void _report(String name, {required bool passed, Object? detail}) {
    if (!passed) _failures++;
    log('${passed ? '통과' : '실패'}  $name${passed ? '' : ' ($detail)'}');
  }

  /// 모두 권한 오류로 거부돼야 한다.
  void _reportDenied(String name, Map<String, _Reply> replies) {
    final wrong = {
      for (final MapEntry(:key, :value) in replies.entries)
        if (!value.isDenied) key: value,
    };
    _report(
      '$name ${replies.length}회 거부',
      passed: wrong.isEmpty,
      detail: wrong,
    );
  }

  Future<_Reply> _send(
    String method,
    String path, {
    Object? body,
    String? token,
    Map<String, String> headers = const {},
  }) async {
    final base = config.url.toString().replaceFirst(RegExp(r'/+$'), '');
    final request = http.Request(method, Uri.parse('$base$path'))
      ..headers.addAll({
        'apikey': config.key,
        'content-type': 'application/json',
        if (token != null) 'authorization': 'Bearer $token',
        ...headers,
      });
    if (body != null) request.body = jsonEncode(body);
    final response = await client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(_sendTimeout);
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    try {
      return _Reply(
        response.statusCode,
        text.isEmpty ? null : jsonDecode(text),
      );
    } on FormatException {
      return _Reply(response.statusCode, null);
    }
  }

  Future<_Reply> _rpc(
    String name,
    Map<String, Object?> body, {
    String? token,
  }) => _send('POST', '/rest/v1/rpc/$name', body: body, token: token);

  Future<void> _checkSettings() async {
    final settings = await _send('GET', '/auth/v1/settings');
    final external = settings['external'];
    final providers = external is Map<String, Object?>
        ? external
        : const <String, Object?>{};
    _report(
      '가입 허용, 이메일 로그인 켬, 익명 로그인 끔, 이메일 확인 켬',
      passed:
          settings['disable_signup'] == false &&
          settings['mailer_autoconfirm'] == false &&
          providers['email'] == true &&
          providers['anonymous_users'] == false,
      detail:
          '$settings, 가입 막음 ${settings['disable_signup']}, '
          '확인 생략 ${settings['mailer_autoconfirm']}, '
          '이메일 ${providers['email']}, 익명 ${providers['anonymous_users']}',
    );
  }

  static const _tables = [
    'profiles',
    'groups',
    'group_members',
    'group_invites',
    'shopping_items',
    'ledger_entries',
    'former_members',
  ];

  Future<void> _checkAnonymous() async {
    _reportDenied('로그인 없이 조회', {
      for (final table in _tables)
        table: await _send('GET', '/rest/v1/$table?limit=1'),
    });

    // 거부되지 않더라도 아무것도 바뀌지 않게 없는 id 만 쓴다.
    final group = {'group_id': _newId()};
    final user = {'user_id': _newId()};
    final member = {'member_id': _newId()};
    const code = {'code': 'ZZZZZZZZ'};
    const name = {'name': accountName};
    final calls = <String, Map<String, Object?>>{
      'save_profile': name,
      'create_group': {...group, ...member, ...name},
      'rename_group': {...group, ...name},
      'delete_group': group,
      'leave_group': group,
      'remove_member': {...group, ...user},
      'transfer_ownership': {...group, ...user},
      'get_or_create_invite': group,
      'revoke_invite': group,
      'register_invite_attempt': code,
      'accept_invite': {...member, ...code},
      'delete_account': {},
      'apply_shopping_changes': {...user, 'changes': <Object>[]},
      'apply_ledger_changes': {...user, 'changes': <Object>[]},
    };
    _reportDenied('로그인 없이 RPC', {
      for (final MapEntry(:key, :value) in calls.entries)
        key: await _rpc(key, value),
    });
  }

  /// GraphQL 은 여러 RPC 를 한 트랜잭션에 묶을 수 있어, 초대 코드 추측 제한을
  /// 되돌릴 수 있다. 그래서 스키마를 아예 노출하지 않는다.
  Future<void> _checkGraphql() async {
    final schema = await _send(
      'GET',
      '/rest/v1/groups',
      headers: {'accept-profile': 'graphql_public'},
    );
    final endpoint = await _send(
      'POST',
      '/graphql/v1',
      body: {'query': '{__typename}'},
    );
    // 노출된 스키마에 테이블이 없을 때의 404 는 닫힌 것이 아니다.
    _report(
      'GraphQL 닫힘',
      passed:
          schema['code'] == 'PGRST106' &&
          (endpoint.status == 404 || endpoint.status == 406),
      detail: [schema, endpoint],
    );
  }

  Future<void> _checkAccounts() async {
    log('');
    log('팀원이 아닌 메일 주소 2개가 필요하다. 이 서버에서 Nest 를 쓰지 않는 주소여야 하고,');
    log('만든 계정은 끝나면 지운다.');
    final emails = [ask('A 주소:').trim(), ask('C 주소:').trim()];
    if (emails.first.toLowerCase() == emails.last.toLowerCase()) {
      throw const CheckStopped('서로 다른 주소가 필요하다');
    }
    final tokens = <String>[];
    try {
      final a = await _signIn('A', emails.first, tokens);
      final c = await _signIn('C', emails.last, tokens);
      await _checkSigningKey(a);
      final rows = await _addRows(a);
      await _addRows(c);
      await _checkReads(a, c);
      await _checkWrites(a, c, rows);
      await _checkSync(a, c, rows);
      await _checkReturningMail(emails.first);
    } finally {
      await _deleteAccounts(tokens);
    }
  }

  /// 이 도구가 지워도 되는 계정이면 토큰을 [tokens] 에 넣는다.
  Future<_Account> _signIn(
    String label,
    String email,
    List<String> tokens,
  ) async {
    final sent = await _sendMail(email);
    if (!sent.isOk) throw CheckStopped('$label 메일을 보내지 못했다 ($sent)');
    final session = await _enterCode('$label 메일', email);
    final token = session['access_token'];
    final user = session['user'];
    if (token is! String || user is! Map<String, Object?>) {
      throw CheckStopped(
        '$label 로그인에 실패했다. 새 주소였다면 확인되지 않은 계정이 남으니 '
        '대시보드의 Authentication > Users 에서 지운다',
      );
    }
    final id = user['id']! as String;

    final profile = await _send(
      'GET',
      '/rest/v1/profiles?id=eq.$id&select=display_name',
      token: token,
    );
    final rows = profile.rows;
    if (rows == null) throw CheckStopped('$label 프로필을 읽지 못했다 ($profile)');
    // 프로필 권한이 잘못된 서버에서는 쓰고 있는 계정도 0행으로 보인다. 그래서
    // 0행이면 이번 로그인에서 처음 확인된 계정일 때만 진행한다.
    final isOurs = rows.isEmpty
        ? _isFirstSignIn(user)
        : (rows.first! as Map<String, Object?>)['display_name'] == accountName;
    if (!isOurs) {
      throw CheckStopped('$label 주소는 이미 이 서버에서 쓰고 있다. 그 계정은 그대로 두었다');
    }
    if (rows.isNotEmpty) {
      // 새 계정으로 시작해야 신규 가입용 메일도 확인할 수 있다.
      log('끊긴 실행이 남긴 계정을 지우고 다시 가입한다.');
      final deleted = await _rpc('delete_account', {}, token: token);
      if (!deleted.isOk) throw CheckStopped('남은 계정을 지우지 못했다 ($deleted)');
      return await _signIn(label, email, tokens);
    }
    tokens.add(token);
    // 여기서 끊겨도 다음 실행이 알아볼 수 있게 이름부터 남긴다.
    final named = await _rpc('save_profile', {
      'name': accountName,
    }, token: token);
    if (!named.isOk) throw CheckStopped('$label 이름을 저장하지 못했다 ($named)');
    _askAboutMail('$label 메일(신규 가입용)');

    final groupId = _newId();
    final replies = [
      await _rpc('create_group', {
        'group_id': groupId,
        'member_id': _newId(),
        'name': accountName,
      }, token: token),
      await _rpc('get_or_create_invite', {'group_id': groupId}, token: token),
    ];
    if (replies.any((r) => !r.isOk)) {
      throw CheckStopped('$label 그룹을 만들지 못했다 $replies');
    }
    return _Account(id: id, token: token, groupId: groupId);
  }

  /// 같은 주소로는 1분에 한 번만 보낼 수 있어 그동안 기다린다.
  Future<_Reply> _sendMail(String email) async {
    for (var retry = 0; ; retry++) {
      final sent = await _send('POST', '/auth/v1/otp', body: {'email': email});
      if (sent.status != 429 || retry == 7) return sent;
      if (retry == 0) log('메일을 다시 보낼 수 있을 때까지 기다린다(1분 안팎).');
      await Future<void>.delayed(mailRetryDelay);
    }
  }

  /// 코드를 세 번까지 묻는다.
  Future<_Reply> _enterCode(String mail, String email) async {
    var session = const _Reply(0, null);
    for (var attempt = 0; attempt < 3 && !session.isOk; attempt++) {
      final code = ask('$mail의 코드:').trim();
      session = await _send(
        'POST',
        '/auth/v1/verify',
        body: {'type': 'email', 'email': email, 'token': code},
      );
      if (!session.isOk) {
        log('코드를 확인하지 못했다 ($session)');
      } else if (!RegExp(r'^\d{6}$').hasMatch(code)) {
        _report('코드가 6자리', passed: false, detail: '앱은 6자리만 받는다');
      }
    }
    return session;
  }

  void _askAboutMail(String mail) {
    final answer = ask('$mail에 코드가 1개만 있고 링크가 없나요? (y/n)');
    _report(
      '$mail에 코드 1개, 링크 0개',
      passed: answer.trim().toLowerCase() == 'y',
      detail: '메일 템플릿 확인',
    );
  }

  /// 이미 가입한 사람에게는 다른 템플릿(`Magic link or OTP`)이 나간다.
  Future<void> _checkReturningMail(String email) async {
    log('이미 가입한 사람이 받는 메일을 확인하려고 A 에게 한 번 더 보낸다.');
    final sent = await _sendMail(email);
    if (!sent.isOk) {
      _report('A 의 두 번째 메일 보내기', passed: false, detail: sent);
      return;
    }
    final session = await _enterCode('A 의 두 번째 메일', email);
    _report('A 가 다시 로그인', passed: session.isOk, detail: session);
    _askAboutMail('A 의 두 번째 메일(기존 사용자용)');
  }

  bool _isFirstSignIn(Map<String, Object?> user) {
    DateTime? read(String name) => DateTime.tryParse('${user[name]}');
    final confirmed = read('email_confirmed_at');
    final signedIn = read('last_sign_in_at');
    return confirmed != null &&
        signedIn != null &&
        signedIn.difference(confirmed).abs() < const Duration(seconds: 5);
  }

  /// PowerSync 는 공개 키로 토큰을 확인하므로 비대칭 키여야 한다.
  Future<void> _checkSigningKey(_Account a) async {
    final algorithm = _decodePart(a.token, 0)?['alg'];
    _report(
      '토큰 서명이 비대칭 키',
      passed: const {'ES256', 'RS256'}.contains(algorithm),
      detail: algorithm,
    );
  }

  Future<_Rows> _addRows(_Account account) async {
    Future<String> add(String function, Map<String, Object?> data) async {
      final id = _newId();
      final reply = await _rpc(function, {
        'user_id': account.id,
        'changes': [
          {'op': 'put', 'id': id, 'data': data},
        ],
      }, token: account.token);
      if (reply.rows case [{'status': 'applied'}]) return id;
      throw CheckStopped('$function 으로 추가하지 못했다 ($reply)');
    }

    return (
      item: await add('apply_shopping_changes', {
        'group_id': account.groupId,
        'name': accountName,
      }),
      entry: await add('apply_ledger_changes', _expense(account)),
    );
  }

  /// [payer] 가 자기 그룹에 적는 1,000원짜리 지출.
  Map<String, Object?> _expense(_Account payer) => {
    'group_id': payer.groupId,
    'kind': 'expense',
    'amount': 1000,
    'title': accountName,
    'category': 'other',
    'spent_on': '2026-01-01',
    'paid_by': payer.id,
    'shares': jsonEncode({payer.id: 1000}),
    'revision': _newId(),
  };

  Future<void> _checkReads(_Account a, _Account c) async {
    final queries = [
      'groups?id=eq.${a.groupId}',
      'groups?select=*,group_members(*,profiles(*))&id=eq.${a.groupId}',
      'group_members?group_id=eq.${a.groupId}',
      'group_members?select=*,groups(*),profiles(*)&group_id=eq.${a.groupId}',
      'profiles?id=eq.${a.id}',
      'profiles?select=*,group_members(*)&id=eq.${a.id}',
    ];
    final own = <int?>[];
    final stolen = <int?>[];
    for (final query in queries) {
      own.add((await _read(a, query)).rows?.length);
      stolen.add((await _read(c, query)).rows?.length);
    }
    _report(
      'A 는 자기 그룹을 읽음',
      passed: own.every((count) => count != null && count > 0),
      detail: '행 수 $own',
    );
    _report(
      'C 에게 A 의 행 0',
      passed: stolen.every((count) => count == 0),
      detail: '행 수 $stolen',
    );

    // 조건을 주지 않아도 자기 것만 보여야 한다.
    final visible = {
      for (final table in ['profiles', 'groups', 'group_members'])
        table: (await _read(c, table)).rows?.length,
    };
    _report(
      'C 의 전체 조회에 자기 것만 보임',
      passed: visible.values.every((count) => count == 1),
      detail: '행 수 $visible',
    );
    _reportDenied('로그인 후 초대·항목 테이블 조회', {
      for (final table in [
        'group_invites',
        'shopping_items',
        'ledger_entries',
        'former_members',
      ])
        table: await _read(c, '$table?limit=1'),
    });
  }

  Future<_Reply> _read(_Account account, String query) =>
      _send('GET', '/rest/v1/$query', token: account.token);

  Future<void> _checkWrites(_Account a, _Account c, _Rows rows) async {
    Future<String> snapshot() async => [
      for (final query in [
        'profiles?id=eq.${a.id}',
        'groups?id=eq.${a.groupId}',
        'group_members?group_id=eq.${a.groupId}&order=id',
      ])
        jsonEncode((await _read(a, query)).body),
      jsonEncode(
        (await _rpc('get_or_create_invite', {
          'group_id': a.groupId,
        }, token: a.token)).body,
      ),
    ].join();

    const name = '침입';
    final before = await snapshot();
    final attempts =
        <
          String,
          ({
            String target,
            Map<String, Object?> row,
            Map<String, Object?> change,
          })
        >{
          'profiles': (
            target: 'id=eq.${a.id}',
            row: {'id': c.id, 'display_name': name},
            change: {'display_name': name},
          ),
          'groups': (
            target: 'id=eq.${a.groupId}',
            row: {'id': _newId(), 'name': name},
            change: {'name': name},
          ),
          'group_members': (
            target: 'group_id=eq.${a.groupId}',
            row: {
              'id': _newId(),
              'group_id': a.groupId,
              'user_id': c.id,
              'role': 'member',
            },
            change: {'role': 'owner'},
          ),
          'group_invites': (
            target: 'group_id=eq.${a.groupId}',
            row: {
              'group_id': a.groupId,
              'code': 'AAAAAAAA',
              'expires_at': '2099-01-01',
              'max_uses': 10,
            },
            change: {'max_uses': 1000},
          ),
          'shopping_items': (
            target: 'id=eq.${rows.item}',
            row: {'id': _newId(), 'group_id': a.groupId, 'name': name},
            change: {'name': name},
          ),
          'ledger_entries': (
            target: 'id=eq.${rows.entry}',
            row: {'id': _newId(), ..._expense(a), 'title': name},
            change: {'title': name},
          ),
          'former_members': (
            target: 'group_id=eq.${a.groupId}',
            row: {
              'id': _newId(),
              'group_id': a.groupId,
              'user_id': c.id,
              'name': name,
            },
            change: {'name': name},
          ),
        };
    final replies = <String, _Reply>{};
    for (final MapEntry(key: table, value: attempt) in attempts.entries) {
      final path = '/rest/v1/$table';
      final target = '$path?${attempt.target}';
      replies.addAll({
        '$table 추가': await _send(
          'POST',
          path,
          body: attempt.row,
          token: c.token,
        ),
        '$table 수정': await _send(
          'PATCH',
          target,
          body: attempt.change,
          token: c.token,
        ),
        '$table 삭제': await _send('DELETE', target, token: c.token),
      });
    }
    _reportDenied('C 의 직접 쓰기', replies);
    if (replies.values.any((reply) => reply.isOk)) {
      log("이 서버에 이름이 '$name' 인 행이 남았을 수 있다.");
    }
    await _checkUploadAttacks(a, c, rows);
    _report(
      'A 의 데이터가 그대로임',
      passed: await snapshot() == before,
      detail: '값이 바뀜',
    );
  }

  /// 장보기와 가계부의 유일한 쓰기 경로로 C 가 A 의 그룹을 노린다.
  Future<void> _checkUploadAttacks(_Account a, _Account c, _Rows rows) async {
    final targets = {
      'apply_shopping_changes': (
        id: rows.item,
        row: {'group_id': a.groupId, 'name': '침입'},
        change: {'name': '침입'},
      ),
      'apply_ledger_changes': (
        id: rows.entry,
        row: {..._expense(a), 'title': '침입'},
        change: {'title': '침입'},
      ),
    };
    final accepted = <String>[];
    for (final MapEntry(key: function, value: target) in targets.entries) {
      final put = {'op': 'put', 'id': _newId(), 'data': target.row};
      final patch = {'op': 'patch', 'id': target.id, 'data': target.change};
      for (final change in [put, patch]) {
        final reply = await _rpc(function, {
          'user_id': c.id,
          'changes': [change],
        }, token: c.token);
        if (reply.rows case [{'status': 'rejected', 'reason': 'not_allowed'}]) {
          continue;
        }
        accepted.add('$function ${change['op']} $reply');
      }
      final posing = await _rpc(function, {
        'user_id': a.id,
        'changes': [put],
      }, token: c.token);
      if (posing['message'] != 'wrong_user') {
        accepted.add('$function A 인 척 $posing');
      }
    }
    _report(
      'C 가 A 의 그룹에 올린 항목과 지출 6회 거부',
      passed: accepted.isEmpty,
      detail: accepted,
    );
  }

  /// PowerSync 는 RLS 를 거치지 않으므로 받는 내용을 따로 확인한다.
  Future<void> _checkSync(_Account a, _Account c, _Rows rows) async {
    if (config.syncUrl == null) {
      log('건너뜀  동기화 서버 (POWERSYNC_URL 이 비어 있음)');
      return;
    }
    // 서명은 그대로 두고 주인만 A 로 바꾼 토큰.
    final parts = c.token.split('.');
    final claims = {...?_decodePart(c.token, 1), 'sub': a.id};
    final forged = [
      parts[0],
      base64Url.encode(utf8.encode(jsonEncode(claims))).replaceAll('=', ''),
      parts[2],
    ].join('.');
    final statuses = [
      for (final token in ['x', forged]) (await _pull(token)).status,
    ];
    _report(
      '동기화 서버가 틀린 토큰과 위조한 토큰을 거부',
      passed: statuses.every((status) => status == 401),
      detail: statuses,
    );

    final wanted = [
      rows.item,
      rows.entry,
      for (final table in [
        'groups',
        'group_members',
        'profiles',
        'shopping_items',
        'ledger_entries',
      ])
        '"object_type":"$table"',
    ];
    final own = await _pullUntil(a.token, wanted);
    _report(
      'A 가 자기 그룹·구성원·프로필·항목·지출을 동기화로 받음',
      passed: own.complete && wanted.every(own.text.contains),
      detail: '${own.status}, ${syncTimeout.inSeconds}초 안에 모두 오지 않음',
    );
    final other = await _pullUntil(c.token, [c.groupId]);
    _report(
      'C 는 자기 그룹만 동기화로 받음',
      passed:
          other.complete &&
          other.text.contains(c.groupId) &&
          ![a.id, a.groupId, rows.item, rows.entry].any(other.text.contains),
      detail: '${other.status}, 자기 그룹이 없거나 A 의 행이 섞임',
    );
  }

  Future<_Pulled> _pullUntil(String token, List<String> wanted) async {
    final watch = Stopwatch()..start();
    while (true) {
      final result = await _pull(token);
      if (result.complete && wanted.every(result.text.contains) ||
          watch.elapsed > syncTimeout) {
        return result;
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  /// 첫 동기화가 끝날 때까지 받은 원문. 끝나지 않아도 서버는 연결 유지용 줄을
  /// 계속 보내므로, 줄 사이의 간격이 아니라 전체 시간을 제한한다.
  Future<_Pulled> _pull(String token) async {
    final watch = Stopwatch()..start();
    final base = config.syncUrl.toString().replaceFirst(RegExp(r'/+$'), '');
    final request = http.Request('POST', Uri.parse('$base/sync/stream'))
      ..headers.addAll({
        'authorization': 'Token $token',
        'content-type': 'application/json',
      })
      ..body = jsonEncode({
        'buckets': <Object>[],
        'include_checksum': true,
        'raw_data': true,
        'client_id': _newId(),
        'streams': {'include_defaults': true, 'subscriptions': <Object>[]},
      });
    final response = await client.send(request).timeout(syncTimeout);
    final status = response.statusCode;
    final lines = StreamIterator(
      response.stream.transform(utf8.decoder).transform(const LineSplitter()),
    );
    final received = StringBuffer();
    try {
      while (status == 200 &&
          await lines.moveNext().timeout(syncTimeout - watch.elapsed)) {
        received.writeln(lines.current);
        if (lines.current.contains('"checkpoint_complete"')) {
          return (status: status, text: '$received', complete: true);
        }
      }
    } on TimeoutException {
      // 끝나지 않은 동기화로 보고한다.
    } finally {
      await lines.cancel();
    }
    return (status: status, text: '$received', complete: false);
  }

  Future<void> _deleteAccounts(List<String> tokens) async {
    var deleted = 0;
    for (final token in tokens) {
      try {
        final reply = await _rpc('delete_account', {}, token: token);
        final after = await _rpc('save_profile', {
          'name': accountName,
        }, token: token);
        if (reply.isOk && after['message'] == 'not_authenticated') deleted++;
      } on Exception {
        // 한 계정을 지우지 못해도 나머지는 지운다.
      }
    }
    _report(
      '점검용 계정 ${tokens.length}개 삭제',
      passed: deleted == tokens.length,
      detail: '$deleted개만 삭제됨. 같은 주소로 다시 실행하면 지운다',
    );
  }
}
