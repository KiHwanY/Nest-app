import 'package:flutter_test/flutter_test.dart';

import 'support/backend.dart';

void main() {
  test('메일의 6자리 코드로 한 번만 로그인할 수 있다', () async {
    final email = newEmail();
    expect((await requestCode(email)).isOk, isTrue);

    final mail = await readMail(email);
    expect(mail.html, isNot(matches('https?://|href')));

    final again = await requestCode(email);
    expect(again.status, 429, reason: '60초 안의 재요청');

    final wrong = mail.code == '000000' ? '111111' : '000000';
    expect((await verifyCode(email, wrong)).status, 403);
    expect((await verifyCode(email, mail.code)).isOk, isTrue);
    expect((await verifyCode(email, mail.code)).status, 403, reason: '재사용');
  });

  test('메일을 확인하지 않고 비밀번호로 가입해 로그인할 수 없다', () async {
    final body = {'email': newEmail(), 'password': 'Attack3r!password'};
    final signUp = await send('POST', '/auth/v1/signup', body: body);
    expect(signUp.json, isNot(contains('access_token')));

    final signIn = await send(
      'POST',
      '/auth/v1/token?grant_type=password',
      body: body,
    );
    expect(signIn.json['error_code'], 'email_not_confirmed');
  });
}
