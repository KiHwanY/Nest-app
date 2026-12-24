/// '엄마가 살게요', '민준이 살게요'. 받침을 알 수 없는 이름에는 조사를 붙이지
/// 않는다.
String buyerText(String name) {
  if (name == '나') return '내가 살게요';
  if (name == '저') return '제가 살게요';
  const firstHangul = 0xAC00;
  const lastHangul = 0xD7A3;
  const finalsPerSyllable = 28;
  final last = name.isEmpty ? 0 : name.codeUnitAt(name.length - 1);
  if (last < firstHangul || last > lastHangul) return '담당 $name';
  final hasFinal = (last - firstHangul) % finalsPerSyllable != 0;
  return '$name${hasFinal ? '이' : '가'} 살게요';
}
