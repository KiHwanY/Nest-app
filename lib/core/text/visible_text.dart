final _hidden = RegExp(
  r'[\u00AD\u061C\u115F\u1160\u17B4\u17B5\u180E\u200B\u200E\u200F'
  r'\u202A-\u202E\u2060-\u206F\u2800\u3164\uFEFF\uFFA0]',
);
final _spaces = RegExp(r'[\u0000-\u001F\u007F-\u009F\s]+');
final _joiners = RegExp(
  r'[ \u034F\u180B-\u180D\u200C\u200D\uFE00-\uFE0F\uFFF9-\uFFFB'
  r'\u{1D173}-\u{1D17A}\u{E0001}-\u{E01EF}]',
  unicode: true,
);

/// 이름에서 숨은 문자를 지우고 공백을 한 칸으로 모은다. 눈에 보이는 글자가
/// 없으면 null. 서버의 `private.clean_name` 과 같은 규칙이다.
///
/// 이모지와 일부 문자 체계에 필요한 연결 문자는 남긴다.
String? cleanVisibleText(String input) {
  final value = input.replaceAll(_hidden, '').replaceAll(_spaces, ' ').trim();
  return value.replaceAll(_joiners, '').isEmpty ? null : value;
}
