/// 물건 그림. 이름은 `assets/art/items/` 의 파일 이름과 같다.
enum ItemArt {
  apple(['사과']),
  banana(['바나나']),
  beer(['맥주', '소주', '와인', '막걸리']),
  bread(['식빵', '빵', '베이글', '토스트', '케이크', '떡', '가래떡', '떡국떡']),
  brush(['칫솔', '치약', '치실']),
  cabbage(['배추', '양배추', '상추', '깻잎', '시금치', '나물', '샐러드', '브로콜리']),
  can(['통조림', '스팸', '캔']),
  carrot(['당근']),
  cheese(['치즈', '버터']),
  chicken(['닭고기', '닭', '치킨']),
  coffee(['커피', '원두', '라떼']),
  detergent(['세제', '섬유유연제', '락스']),
  egg(['계란', '달걀']),
  fish(['생선', '물고기', '고등어', '연어', '갈치', '오징어', '새우', '멸치']),
  garlic(['마늘', '생강']),
  grape(['포도']),
  icecream(['아이스크림', '빙수']),
  jar(['고추장', '된장', '쌈장', '김치', '꿀', '잼']),
  juice(['주스', '콜라', '사이다', '음료', '탄산수']),
  leek(['대파', '쪽파', '실파', '파', '부추']),
  meat(['고기', '삼겹살', '목살', '한우', '불고기', '소시지', '햄', '베이컨']),
  milk(['우유', '두유', '요거트', '요구르트']),
  mushroom(['버섯']),
  noodle(['라면', '국수', '파스타', '우동', '냉면', '만두']),
  oil(['식용유', '참기름', '들기름', '올리브유', '간장', '식초', '소스', '케첩']),
  onion(['양파']),
  orange(['귤', '감귤', '오렌지', '한라봉', '레몬']),
  pet(['사료', '간식캔', '고양이', '강아지']),
  potato(['감자', '고구마']),
  rice(['쌀', '밥', '쌀밥', '김밥', '볶음밥', '현미', '햇반', '밀가루']),
  salt(['소금', '설탕', '후추', '조미료']),
  snack(['과자', '새우깡', '감자칩', '초콜릿', '사탕', '캔디', '젤리']),
  soap(['비누', '샴푸', '린스', '바디워시', '핸드워시', '로션']),
  strawberry(['딸기']),
  tissue(['휴지', '티슈', '키친타월']),
  tofu(['두부']),
  tomato(['토마토']),
  trash(['쓰레기봉투', '봉투']),
  water(['생수', '물']),

  /// 아는 이름이 없을 때.
  basket([]);

  new(this.keywords);

  final List<String> keywords;

  String get path => 'items/$name';

  /// 우리말은 뒤쪽이 무엇인지를 정하므로('딸기우유' 는 우유) 가장 뒤에서 끝나는
  /// 단어를, 같으면 긴 단어를 고른다.
  static ItemArt of(String itemName) {
    final name = itemName
        .replaceAllMapped(
          // '물2L' 의 숫자와 단위는 이름이 아니다.
          RegExp(r'\d+(\.\d+)?[a-zA-Z]*'),
          (_) => ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    var best = basket;
    var bestEnd = 0;
    var bestLength = 0;
    for (final art in values) {
      for (final keyword in art.keywords) {
        final end = _endOf(name, keyword);
        if (end > bestEnd || (end == bestEnd && keyword.length > bestLength)) {
          if (end == 0) continue;
          best = art;
          bestEnd = end;
          bestLength = keyword.length;
        }
      }
    }
    return best;
  }

  /// 다른 낱말의 일부이기 쉬운 한 글자는 띄어 쓴 낱말일 때만 맞는 것으로 본다.
  static const _wholeWordOnly = {'파', '귤', '물', '쌀', '밥', '꿀', '떡', '햄'};

  static int _endOf(String name, String keyword) {
    // '캔디', '캔들' 은 통조림이 아니다.
    if (keyword == '캔') {
      return RegExp('캔(?![가-힣])').allMatches(name).lastOrNull?.end ?? 0;
    }
    if (!_wholeWordOnly.contains(keyword)) {
      final start = name.lastIndexOf(keyword);
      return start < 0 ? 0 : start + keyword.length;
    }
    final padded = ' $name ';
    final start = padded.lastIndexOf(' $keyword ');
    return start < 0 ? 0 : start + keyword.length;
  }
}
