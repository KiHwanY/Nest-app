import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// 위에서 떨어져 제자리에 멈추는 색종이. 글자를 가리지 않게 양옆에 둔다.
class ConfettiPainter extends CustomPainter {
  const new(this.progress) : super(repaint: progress);

  static const _pieces = 30;
  static const _colors = [
    Color(0xFFE5382B),
    Color(0xFF1F8A56),
    Color(0xFFFFFFFF),
    Color(0xFF38B6CF),
    Color(0xFFFF9FB0),
  ];

  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final fall = Curves.easeOutCubic.transform(progress.value);
    for (var i = 0; i < _pieces; i++) {
      final side = (i * 37 % 100) / 100 * size.width * .2;
      final x = i.isEven ? 6 + side : size.width - 6 - side;
      final rest = 14 + (i * 53 % 100) / 100 * (size.height - 60);
      final y = rest - (1 - fall) * size.height;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(i * .9 + (1 - fall) * 2 * math.pi)
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: 7 + i % 3 * 3,
              height: 7 + i % 2 * 5,
            ),
            Radius.circular(i % 4 == 0 ? 6 : 1.5),
          ),
          Paint()..color = _colors[i % _colors.length],
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
