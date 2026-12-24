import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';

/// 아래쪽 두께와 옅은 그림자가 있는 흰 카드. 안의 [ListTile] 물결도 보인다.
class RaisedCard extends StatelessWidget {
  const new({
    required this.child,
    this.color = Colors.white,
    this.isRaised = true,
    this.margin = const EdgeInsets.only(bottom: 10),
    super.key,
  });

  final Widget child;
  final Color color;
  final bool isRaised;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return Padding(
      padding: margin,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: isRaised
              ? const [
                  BoxShadow(
                    color: Color(0x1F8A2A1A),
                    blurRadius: 14,
                    offset: Offset(0, 7),
                  ),
                  BoxShadow(color: NestColors.peachEdge, offset: Offset(0, 2)),
                ]
              : null,
        ),
        child: Material(
          color: color,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      ),
    );
  }
}
