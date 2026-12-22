import 'package:characters/characters.dart';
import 'package:nest/core/text/visible_text.dart';

extension type const GroupName._(String value) {
  static const int maxLength = 30;

  static GroupName? tryParse(String input) {
    final value = cleanVisibleText(input);
    if (value == null || value.characters.length > maxLength) return null;
    return GroupName._(value);
  }
}
