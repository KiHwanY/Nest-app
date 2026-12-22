import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/auth/domain/email_address.dart';

void main() {
  test('이메일은 공백을 없애고 소문자로 바꾼다', () {
    expect(
      EmailAddress.tryParse(' Mom@Example.COM ')?.value,
      'mom@example.com',
    );
  });

  for (final input in [
    '',
    'mom',
    'mom@',
    '@a.com',
    'a b@c.com',
    'a@b',
    'a@@b.c',
  ]) {
    test('이메일이 아니면 거부한다: "$input"', () {
      expect(EmailAddress.tryParse(input), isNull);
    });
  }

  test('이름은 눈에 보이는 글자 20자까지다', () {
    expect(DisplayName.tryParse('  '), isNull);
    expect(DisplayName.tryParse(' 엄마 ')?.value, '엄마');
    expect(DisplayName.tryParse('👨‍👩‍👧' * 20), isNotNull);
    expect(DisplayName.tryParse('가' * 21), isNull);
  });
}
