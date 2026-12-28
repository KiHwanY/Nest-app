import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/nest_art.dart';

/// 구성원의 얼굴. 이름이 가족 호칭이면 어울리는 사람을, 아니면 성별을 짐작하지
/// 않도록 동물을 쓴다. 같은 사람은 모든 화면과 휴대폰에서 같은 얼굴이다.
class MemberAvatar extends StatelessWidget {
  const new({
    required this.userId,
    required this.name,
    this.size = 44,
    super.key,
  });

  final String userId;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: avatarColorOf(userId),
    ),
    child: NestArt('faces/${avatarFaceOf(userId: userId, name: name)}'),
  );
}

const _faceByTitle = {
  '할머니': 'grandma',
  '할아버지': 'grandpa',
  '엄마': 'mom',
  '어머니': 'mom',
  '아빠': 'dad',
  '아버지': 'dad',
};
const _animals = ['cat', 'bear', 'rabbit', 'bird', 'dog'];
const _colors = [
  Color(0xFFFFB3C0),
  Color(0xFF8FD8EC),
  Color(0xFFFFDC6B),
  Color(0xFFB7E3A8),
  Color(0xFFD3BDF0),
  Color(0xFFFFC49B),
];

String avatarFaceOf({required String userId, required String name}) {
  for (final MapEntry(key: title, value: face) in _faceByTitle.entries) {
    if (name.contains(title)) return face;
  }
  return _animals[_stableHash(userId) % _animals.length];
}

Color avatarColorOf(String userId) =>
    _colors[_stableHash(userId) ~/ _animals.length % _colors.length];

/// `String.hashCode` 는 실행 환경마다 다를 수 있어 직접 센다.
int _stableHash(String value) =>
    value.codeUnits.fold(7, (hash, unit) => (hash * 31 + unit) & 0x3fffffff);
