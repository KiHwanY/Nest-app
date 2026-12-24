import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';

/// 화면 위쪽의 큰 그림. 아래 내용이 둥근 종이처럼 그림에 겹쳐 보인다.
class SceneBanner extends StatelessWidget {
  const new({
    required this.size,
    required this.child,
    this.maxHeightFactor = .5,
    this.alignment = Alignment.topCenter,
    super.key,
  });

  /// 그림의 원래 크기. 폭에 맞춰 늘리고, 너무 높으면 자른다.
  final Size size;
  final double maxHeightFactor;
  final Alignment alignment;
  final Widget child;

  /// 이보다 낮은 화면에서는 내용이 먼저다.
  static bool fits(BuildContext context) =>
      MediaQuery.sizeOf(context).height >= 600;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      return SizedBox(
        width: width,
        height: math.min(
          width * size.height / size.width,
          MediaQuery.sizeOf(context).height * maxHeightFactor,
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: FittedBox(
                fit: BoxFit.cover,
                alignment: alignment,
                clipBehavior: Clip.hardEdge,
                child: SizedBox.fromSize(size: size, child: child),
              ),
            ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: -1,
              height: 24,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: NestColors.cream,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
