/// 헷갈리는 글자(I, L, O, U)를 뺀 32종 8자.
extension type const InviteCode._(String value) {
  static final _ignored = RegExp(r'[\s\-\u2010-\u2015\u2212]');
  static final _format = RegExp(r'^[0-9A-HJKMNP-TV-Z]{8}$');

  /// 대소문자, 공백, 하이픈을 무시하고 헷갈리는 글자를 숫자로 바꾼다.
  static InviteCode? tryParse(String input) {
    final value = input
        .replaceAll(_ignored, '')
        .toUpperCase()
        .replaceAll('O', '0')
        .replaceAll(RegExp('[IL]'), '1');
    return _format.hasMatch(value) ? InviteCode._(value) : null;
  }

  String get formatted => '${value.substring(0, 4)}-${value.substring(4)}';
}
