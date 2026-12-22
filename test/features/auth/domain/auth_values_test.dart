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

  test('이름은 보이지 않는 문자와 줄바꿈을 정리한다', () {
    expect(DisplayName.tryParse('\u200B\uFEFF'), isNull);
    expect(DisplayName.tryParse('엄\u200B마')?.value, '엄마');
    expect(DisplayName.tryParse('엄마\n아빠')?.value, '엄마 아빠');
    expect(DisplayName.tryParse('엄마   아빠')?.value, '엄마 아빠');
    expect(DisplayName.tryParse('\u202E엄마')?.value, '엄마');
    for (final hidden in [
      '\u2060',
      '\u3164',
      '\u200D\uFE0F',
      '\u3000',
      '\u034F',
      '\u{E0100}',
    ]) {
      expect(DisplayName.tryParse(hidden), isNull);
    }
    // 가족 이모지의 ZWJ 는 지우지 않는다.
    expect(DisplayName.tryParse('👨‍👩‍👧')?.value, '👨‍👩‍👧');
  });
}
