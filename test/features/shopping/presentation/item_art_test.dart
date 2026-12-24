import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/shopping/presentation/buyer_text.dart';
import 'package:nest/features/shopping/presentation/item_art.dart';

void main() {
  const cases = {
    '우유': ItemArt.milk,
    '서울우유 1L': ItemArt.milk,
    '딸기우유': ItemArt.milk,
    '우유식빵': ItemArt.bread,
    '사과': ItemArt.apple,
    '사과 주스': ItemArt.juice,
    '대파': ItemArt.leek,
    '국산 파': ItemArt.leek,
    '양파': ItemArt.onion,
    '파스타': ItemArt.noodle,
    '파인애플': ItemArt.basket,
    '물': ItemArt.water,
    '물티슈': ItemArt.tissue,
    '선물 포장': ItemArt.basket,
    '감자칩': ItemArt.snack,
    '양배추': ItemArt.cabbage,
    '건전지': ItemArt.basket,
    '딸기잼': ItemArt.jar,
    '닭고기': ItemArt.chicken,
    '물고기': ItemArt.fish,
    '캔디': ItemArt.snack,
    '캔들': ItemArt.basket,
    '참치캔': ItemArt.can,
    '감귤': ItemArt.orange,
    '김밥': ItemArt.rice,
    '물2L': ItemArt.water,
    '2L생수': ItemArt.water,
    '1+1 우유': ItemArt.milk,
    '30구계란': ItemArt.egg,
    '2 사과': ItemArt.apple,
    '참치캔(4개)': ItemArt.can,
    '새우깡': ItemArt.snack,
    '우유 2개': ItemArt.milk,
    '2% 우유': ItemArt.milk,
    '3분카레': ItemArt.basket,
    '': ItemArt.basket,
  };
  for (final MapEntry(key: name, value: art) in cases.entries) {
    test("'$name' 의 그림은 ${art.name}", () => expect(ItemArt.of(name), art));
  }

  test('모든 물건의 그림 파일이 있다', () {
    for (final art in ItemArt.values) {
      expect(File('assets/art/${art.path}.svg').existsSync(), isTrue);
    }
  });

  test('받침에 맞는 조사를 붙이고, 한글이 아니면 붙이지 않는다', () {
    expect(buyerText('엄마'), '엄마가 살게요');
    expect(buyerText('민준'), '민준이 살게요');
    expect(buyerText('나'), '내가 살게요');
    expect(buyerText('Kim'), '담당 Kim');
  });
}
