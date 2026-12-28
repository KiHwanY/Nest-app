import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 가운데에서 퍼지는 햇살 무늬.
class SunburstPainter extends CustomPainter {
  const new({required this.color, this.center = Alignment.center});

  static const _rays = 14;

  final Color color;
  final Alignment center;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = center.alongSize(size);
    final radius = size.width + size.height;
    const step = 2 * math.pi / _rays;
    final path = Path();
    for (var i = 0; i < _rays; i++) {
      Offset edge(double turn) =>
          origin + Offset.fromDirection(turn * step, radius);
      path.addPolygon([origin, edge(i.toDouble()), edge(i + 0.5)], true);
    }
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(SunburstPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.center != center;
}
