import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// 로컬 Supabase 에 실제 HTTP 요청을 보낸다. 앱 코드를 거치지 않아야 앱이
/// 막아 주지 않는 공격까지 시험할 수 있다.
const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
const _mailUrl = String.fromEnvironment(
  'MAILPIT_URL',
  defaultValue: 'http://127.0.0.1:54324',
);

final _random = Random.secure();
final _client = HttpClient();

/// 형식만 맞는 임의의 id. 순서는 의미가 없다.
String newUuid() {
  String hex(int length) =>
      [for (var i = 0; i < length; i++) _random.nextInt(16).toRadixString(16)]
          .join();
  return '${hex(8)}-${hex(4)}-7${hex(3)}-8${hex(3)}-${hex(12)}';
}

String newEmail() => 'test-${newUuid()}@example.test';

final class Reply {
  const new(this.status, this.body);

  final int status;
  final Object? body;

  bool get isOk => status >= 200 && status < 300;
  List<Object?> get rows => body! as List<Object?>;
  Map<String, Object?> get json => body! as Map<String, Object?>;

  /// RPC 가 거부한 이유.
  Object? get reason => json['message'];

  @override
  String toString() => '$status $body';
}

Future<Reply> send(
  String method,
  String path, {
  Object? body,
  String? token,
  String base = _url,
}) async {
  // 실수로 실제 서버에 침투 테스트를 돌리지 않게 한다.
  final uri = Uri.parse('$base$path');
  if (uri.host != '127.0.0.1' && uri.host != 'localhost') {
    throw StateError('로컬 Supabase 에서만 실행할 수 있다');
  }
  final request = await _client.openUrl(method, uri);
  request.headers
    ..set('apikey', _key)
    ..contentType = ContentType.json;
  if (token != null) request.headers.set('Authorization', 'Bearer $token');
  if (body != null) request.write(jsonEncode(body));
  final response = await request.close();
  final text = await utf8.decodeStream(response);
  return Reply(response.statusCode, text.isEmpty ? null : jsonDecode(text));
}

final class TestUser {
  const new(this.id, this.email, this.token);

  final String id;
  final String email;
  final String token;

  Future<Reply> rpc(String name, [Map<String, Object?> arguments = const {}]) =>
      send('POST', '/rest/v1/rpc/$name', body: arguments, token: token);

  Future<Reply> select(String query) =>
      send('GET', '/rest/v1/$query', token: token);
}

Future<Reply> requestCode(String email) =>
    send('POST', '/auth/v1/otp', body: {'email': email});

Future<Reply> verifyCode(String email, String code) => send(
  'POST',
  '/auth/v1/verify',
  body: {'type': 'email', 'email': email, 'token': code},
);

/// [email] 로 온 가장 최근 메일.
Future<({String html, String code})> readMail(String email) async {
  for (var attempt = 0; attempt < 50; attempt++) {
    final found = await send(
      'GET',
      '/api/v1/search?query=${Uri.encodeQueryComponent('to:$email')}',
      base: _mailUrl,
    );
    final messages = found.json['messages']! as List<Object?>;
    if (messages.isNotEmpty) {
      final id = (messages.first! as Map<String, Object?>)['ID'];
      final mail = await send('GET', '/api/v1/message/$id', base: _mailUrl);
      final codes = RegExp(r'\b\d{6}\b')
          .allMatches(mail.json['Text']! as String)
          .toList();
      if (codes.length != 1) throw StateError('메일의 코드가 1개가 아니다');
      return (html: mail.json['HTML']! as String, code: codes.single.group(0)!);
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw StateError('메일이 오지 않았다');
}

/// 메일 코드로 로그인한 사용자. [name] 이 있으면 프로필도 만든다.
Future<TestUser> signIn({String? name = '테스트'}) async {
  final email = newEmail();
  await requestCode(email);
  final session = await verifyCode(email, (await readMail(email)).code);
  final user = TestUser(
    (session.json['user']! as Map<String, Object?>)['id']! as String,
    email,
    session.json['access_token']! as String,
  );
  if (name != null) await user.rpc('save_profile', {'name': name});
  return user;
}

Future<List<TestUser>> signInMany(int count) =>
    Future.wait([for (var i = 0; i < count; i++) signIn()]);

Future<String> createGroup(TestUser owner) async {
  final id = newUuid();
  final reply = await owner.rpc('create_group', {
    'group_id': id,
    'member_id': newUuid(),
    'name': '우리집',
  });
  if (!reply.isOk) throw StateError('그룹 생성 실패: $reply');
  return id;
}

Future<String> inviteCode(
  TestUser owner,
  String groupId, {
  bool renew = false,
}) async {
  final reply = await owner.rpc('get_or_create_invite', {
    'group_id': groupId,
    'renew': renew,
  });
  return (reply.rows.single! as Map<String, Object?>)['code']! as String;
}

/// 참여 결과의 상태 값. 시도를 기록하지 못하면 `rate_limited`.
Future<String> join(TestUser user, String code) async {
  final attempt = await user.rpc('register_invite_attempt', {'code': code});
  if (attempt.body == false) return 'rate_limited';
  if (!attempt.isOk) throw StateError('시도 기록 실패: $attempt');
  final reply = await user.rpc('accept_invite', {
    'member_id': newUuid(),
    'code': code,
  });
  return reply.json['status']! as String;
}
