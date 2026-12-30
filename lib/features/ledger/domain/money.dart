/// 지출 하나의 최대 금액. 서버의 제한과 같다.
const maxWon = 999999999;

/// `13,333원`. 음수에는 `-` 를 붙인다.
String formatWon(int won) => '${groupDigits(won)}원';

/// 세 자리마다 쉼표를 넣는다.
String groupDigits(int value) {
  final digits = value.abs().toString();
  final grouped = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(',');
    grouped.write(digits[i]);
  }
  return '$grouped';
}

/// 사람이 적은 금액. 쉼표와 공백, 끝의 '원' 은 무시한다. 숫자가 아니면 null.
/// 범위는 확인하지 않는다. 너무 긴 숫자도 [maxWon] 보다 큰 값이 된다.
int? parseWon(String text) {
  final digits = text.replaceAll(RegExp(r'[,\s]'), '');
  final number = digits.endsWith('원')
      ? digits.substring(0, digits.length - 1)
      : digits;
  return RegExp(r'^\d+$').hasMatch(number)
      ? int.tryParse(number) ?? maxWon + 1
      : null;
}
