/// 이름이 서버에 저장하는 코드다. 바꾸면 기존 지출의 분류를 잃는다.
enum LedgerCategory {
  groceries('식비·장보기'),
  dining('외식'),
  housing('주거·공과금'),
  household('생활용품'),
  transport('교통'),
  health('의료'),
  education('육아·교육'),
  leisure('여가'),
  other('기타');

  new(this.label);

  /// 새 버전의 앱이 추가한 코드는 "기타" 로 보인다.
  factory parse(String? code) =>
      values.where((category) => category.name == code).firstOrNull ?? other;

  final String label;
}
