import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';

/// 빨강과 흰색 줄무늬 차양. 위쪽 [roofHeight] 는 상태 표시줄이 읽히도록 한 색이다.
class AwningPainter extends CustomPainter {
  const new({required this.roofHeight});

  static const _stripeWidth = 40.0;
  static const _scallop = 16.0;

  final double roofHeight;

  @override
  void paint(Canvas canvas, Size size) {
    // 양쪽 끝이 빨강이 되도록 줄 수를 홀수로 맞춘다.
    final count = math.max(3, (size.width / _stripeWidth / 2).round() * 2 + 1);
    final width = size.width / count;
    final flat = size.height - _scallop;
    for (var i = 0; i < count; i++) {
      final rect = Rect.fromLTWH(i * width, 0, width, size.height);
      final cloth = Path()
        ..moveTo(rect.left, 0)
        ..lineTo(rect.right, 0)
        ..lineTo(rect.right, flat)
        ..arcToPoint(
          Offset(rect.left, flat),
          radius: Radius.elliptical(width / 2, _scallop - 1),
        )
        ..close();
      canvas
        ..drawShadow(cloth, const Color(0x99000000), 3, false)
        ..drawPath(
          cloth,
          Paint()
            ..color = i.isEven ? NestColors.awningRed : NestColors.awningWhite,
        )
        ..drawPath(
          cloth,
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0x33000000), Color(0x26FFFFFF), Color(0x1F000000)],
              stops: [0, .25, 1],
            ).createShader(rect),
        );
    }
    final roof = Rect.fromLTWH(0, 0, size.width, roofHeight);
    canvas
      ..drawRect(roof, Paint()..color = NestColors.tomatoShade)
      ..drawRect(
        Rect.fromLTWH(0, roofHeight, size.width, 4),
        Paint()..color = NestColors.tomatoDeep,
      );
  }

  @override
  bool shouldRepaint(AwningPainter oldDelegate) =>
      oldDelegate.roofHeight != roofHeight;
}
