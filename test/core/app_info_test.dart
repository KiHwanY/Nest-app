import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/app_info.dart';

void main() {
  test('JSON으로 변환했다가 되돌려도 값이 같다', () {
    const info = AppInfo(name: 'Nest', version: '1.0.0');

    final json = jsonDecode(jsonEncode(info)) as Map<String, Object?>;

    expect(json, {'name': 'Nest', 'version': '1.0.0'});
    expect(AppInfo.fromJson(json), info);
  });
}
