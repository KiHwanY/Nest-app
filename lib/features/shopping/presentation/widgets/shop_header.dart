import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/core/widgets/nest_art.dart';
import 'package:nest/features/shopping/presentation/widgets/awning_painter.dart';

/// 과일 가게. 목록을 내리면 간판과 차양만 남는다.
class ShopHeader extends StatelessWidget {
  const new({
    required this.sign,
    required this.isTyping,
    required this.onOpenGroups,
    super.key,
  });

  static const double _sceneAspect = 186 / 320;

  /// 이보다 낮은 화면이나 키보드가 뜬 동안에는 물건이 보이도록 가게를 접는다.
  static const _minHeightForScene = 640.0;

  final Widget sign;

  /// 키보드가 떠 있다. Scaffold 안에서는 알 수 없어 밖에서 받는다.
  final bool isTyping;
  final VoidCallback onOpenGroups;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final signHeight = math.max<double>(54, media.textScaler.scale(22) * 1.6);
    final hasScene = media.size.height >= _minHeightForScene && !isTyping;
    return SliverPersistentHeader(
      pinned: true,
      delegate: _ShopHeaderDelegate(
        sign: sign,
        onOpenGroups: onOpenGroups,
        safeArea: media.padding,
        signHeight: signHeight,
        sceneHeight: hasScene
            ? math.min(media.size.width * _sceneAspect, media.size.height * .27)
            : 0,
      ),
    );
  }
}

class _ShopHeaderDelegate extends SliverPersistentHeaderDelegate {
  const new({
    required this.sign,
    required this.onOpenGroups,
    required this.safeArea,
    required this.signHeight,
    required this.sceneHeight,
  });

  static const _signTop = 6.0;
  static const _scallop = 18.0;

  /// 가게 그림의 윗부분은 차양 뒤에 가려진다.
  static const _behindAwning = 26.0;

  final Widget sign;
  final VoidCallback onOpenGroups;
  final EdgeInsets safeArea;
  final double signHeight;
  final double sceneHeight;

  @override
  double get minExtent => safeArea.top + _signTop + signHeight + _scallop;

  @override
  double get maxExtent => minExtent + math.max(0, sceneHeight - _behindAwning);

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final isOpen = maxExtent - shrinkOffset > minExtent + 1;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ClipRect(
        child: Stack(
          children: [
            if (isOpen) ...[
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: sceneHeight,
                child: NestArt.scene(
                  NestScene.shop,
                  fit: BoxFit.cover,
                  alignment: Alignment.bottomCenter,
                ),
              ),
              const Positioned(
                left: 0,
                right: 0,
                bottom: -1,
                height: 22,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: NestColors.peach,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(26),
                    ),
                  ),
                ),
              ),
            ],
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: minExtent,
              child: CustomPaint(
                painter: AwningPainter(roofHeight: safeArea.top),
              ),
            ),
            Positioned(
              left: safeArea.left + 12,
              right: safeArea.right + 8,
              top: safeArea.top + _signTop,
              height: signHeight,
              child: Row(
                spacing: 8,
                children: [
                  // 간판이 가운데 오도록 오른쪽 버튼과 같은 너비를 둔다.
                  const SizedBox(
                    width: 48,
                    child: NestArt('faces/bird', height: 42),
                  ),
                  Expanded(
                    child: Center(
                      child: Semantics(
                        header: true,
                        namesRoute:
                            defaultTargetPlatform == TargetPlatform.android
                            ? true
                            : null,
                        child: _SignBoard(child: sign),
                      ),
                    ),
                  ),
                  IconButton.filled(
                    key: const Key('shopping.openGroups'),
                    tooltip: '그룹',
                    style: IconButton.styleFrom(
                      backgroundColor: NestColors.sign,
                      foregroundColor: NestColors.tomatoDeep,
                      side: const BorderSide(color: NestColors.wood, width: 2),
                    ),
                    icon: const Icon(Icons.cottage),
                    onPressed: onOpenGroups,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_ShopHeaderDelegate oldDelegate) =>
      oldDelegate.sign != sign ||
      oldDelegate.safeArea != safeArea ||
      oldDelegate.signHeight != signHeight ||
      oldDelegate.sceneHeight != sceneHeight;
}

class _SignBoard extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: NestColors.sign,
      border: Border.all(color: NestColors.wood, width: 3),
      borderRadius: BorderRadius.circular(10),
      boxShadow: const [
        BoxShadow(color: Color(0x66000000), offset: Offset(0, 3)),
      ],
    ),
    child: Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.titleLarge!
            .copyWith(color: const Color(0xFFC9241B)),
        child: IconTheme.merge(
          data: const IconThemeData(color: Color(0xFFC9241B)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(widthFactor: 1, child: child),
          ),
        ),
      ),
    ),
  );
}
