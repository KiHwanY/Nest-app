import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';

/// 가격표 모양의 수량.
class QuantityTag extends StatelessWidget {
  const new(this.quantity, {super.key});

  final String quantity;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: const _TagClipper(),
    child: ColoredBox(
      color: NestColors.lemon,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 4, 9, 4),
        child: Text(
          quantity,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: NestColors.onLemon,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}

class _TagClipper extends CustomClipper<Path> {
  const new();

  static const _tip = 9.0;

  @override
  Path getClip(Size size) => Path()
    ..addPolygon([
      const Offset(_tip, 0),
      Offset(size.width, 0),
      Offset(size.width, size.height),
      Offset(_tip, size.height),
      Offset(0, size.height / 2),
    ], true);

  @override
  bool shouldReclip(_TagClipper oldClipper) => false;
}
