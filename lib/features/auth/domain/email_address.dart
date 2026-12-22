/// 형식만 확인한 이메일. 실제로 받을 수 있는지는 코드로 확인한다.
extension type const EmailAddress._(String value) {
  static final RegExp _pattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@.]+$');

  static EmailAddress? tryParse(String input) {
    final value = input.trim().toLowerCase();
    if (value.length > 254 || !_pattern.hasMatch(value)) return null;
    return EmailAddress._(value);
  }
}
