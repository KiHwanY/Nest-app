import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/text/visible_text.dart';

void main() {
  test('서버와 같이 200 코드포인트까지 받는다', () {
    expect(cleanVisibleText('가' * 200), hasLength(200));
    expect(cleanVisibleText('가' * 201), isNull);
    // 가족 이모지 하나는 5 코드포인트다.
    expect(cleanVisibleText('👨‍👩‍👧' * 40), isNotNull);
    expect(cleanVisibleText('👨‍👩‍👧' * 41), isNull);
  });
}
