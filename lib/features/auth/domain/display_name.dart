import 'package:characters/characters.dart';

/// 그룹 구성원에게 보이는 이름.
extension type const DisplayName._(String value) {
  static const int maxLength = 20;

  static DisplayName? tryParse(String input) {
    final value = input.trim();
    if (value.isEmpty || value.characters.length > maxLength) return null;
    return DisplayName._(value);
  }
}
