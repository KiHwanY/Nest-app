import 'package:characters/characters.dart';
import 'package:nest/core/text/visible_text.dart';

/// 그룹 구성원에게 보이는 이름.
extension type const DisplayName._(String value) {
  static const int maxLength = 20;

  static DisplayName? tryParse(String input) {
    final value = cleanVisibleText(input);
    if (value == null || value.characters.length > maxLength) return null;
    return DisplayName._(value);
  }
}
