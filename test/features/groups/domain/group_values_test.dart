import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/invite_code.dart';

void main() {
  test('그룹 이름은 보이는 글자 1~30자, 200 코드포인트까지 받는다', () {
    expect(GroupName.tryParse('  우리   집 ')?.value, '우리 집');
    expect(GroupName.tryParse('가' * 30), isNotNull);
    expect(GroupName.tryParse('🏠' * 30), isNotNull);

    expect(GroupName.tryParse('   '), isNull);
    expect(GroupName.tryParse('가' * 31), isNull);
    // 가족 이모지 하나는 7 코드포인트라 30개면 서버의 한도를 넘는다.
    expect(GroupName.tryParse('👨‍👩‍👧‍👦' * 30), isNull);
    expect(GroupName.tryParse('\u200B\u2060'), isNull);
  });

  test('초대 코드는 표기가 달라도 같은 값이 된다', () {
    expect(InviteCode.tryParse('abcd-efgh')?.value, 'ABCDEFGH');
    expect(InviteCode.tryParse(' ABCD EFGH\n')?.value, 'ABCDEFGH');
    expect(InviteCode.tryParse('ABCD–EFGH')?.value, 'ABCDEFGH');
    expect(InviteCode.tryParse('OIL0-1234')?.value, '01101234');
    expect(InviteCode.tryParse('abcdefgh')?.formatted, 'ABCD-EFGH');
  });

  test('형식이 틀린 초대 코드를 거부한다', () {
    for (final input in ['', 'ABCDEFG', 'ABCDEFGHJ', 'ABCDEFGU', 'ABCD_EFG']) {
      expect(InviteCode.tryParse(input), isNull, reason: input);
    }
  });
}
