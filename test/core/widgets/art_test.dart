import 'dart:io';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/widgets/member_avatar.dart';
import 'package:nest/core/widgets/nest_art.dart';

void main() {
  test('모든 그림을 앱의 SVG 해석기가 읽는다', () async {
    final files = Directory('assets/art')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.svg'))
        .toList();
    expect(files.length, greaterThan(50));
    for (final file in files) {
      final bytes = await SvgStringLoader(file.readAsStringSync())
          .loadBytes(null);
      expect(bytes.lengthInBytes, greaterThan(100), reason: file.path);
    }
  });

  test('장면의 그림 파일이 있다', () {
    for (final scene in NestScene.values) {
      expect(File('assets/art/scenes/${scene.name}.svg').existsSync(), isTrue);
    }
  });

  test('가족 호칭은 사람, 그 밖의 이름은 동물이고 늘 같다', () {
    String face(String name, [String id = 'u1']) =>
        avatarFaceOf(userId: id, name: name);
    expect(face('엄마'), 'mom');
    expect(face('우리 아빠'), 'dad');
    expect(face('외할머니'), 'grandma');
    expect(face('할아버지'), 'grandpa');
    expect(face('민수'), face('지영'));
    final animals = {for (var i = 0; i < 100; i++) face('민수', 'user-$i')};
    expect(animals, {'cat', 'bear', 'rabbit', 'bird', 'dog'});
    for (final name in {...animals, 'mom', 'dad', 'grandma', 'grandpa'}) {
      expect(File('assets/art/faces/$name.svg').existsSync(), isTrue);
    }
  });
}
