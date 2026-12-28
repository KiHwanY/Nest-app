import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/nest_art.dart';
import 'package:nest/core/widgets/sunburst.dart';
import 'package:nest/features/shopping/presentation/widgets/confetti_painter.dart';

/// 다 담았을 때의 축하. 방금 마지막 물건을 담았으면 [isJustDone] 이라 움직이고,
/// 이미 다 담긴 목록을 열면 멈춘 그림이다.
class CelebrationCard extends StatefulWidget {
  const new({
    required this.count,
    required this.isJustDone,
    required this.onPlayed,
    super.key,
  });

  final int count;
  final bool isJustDone;
  final VoidCallback onPlayed;

  @override
  State<CelebrationCard> createState() => _CelebrationCardState();
}

class _CelebrationCardState extends State<CelebrationCard>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  bool _isStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isStarted) return;
    _isStarted = true;
    if (widget.isJustDone) widget.onPlayed();
    if (widget.isJustDone && !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // 낮은 화면에서는 완료 목록이 바로 보이게 그림을 줄인다.
    final isShort = MediaQuery.sizeOf(context).height < 700;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFFFC83D),
        borderRadius: BorderRadius.circular(28),
      ),
      child: CustomPaint(
        painter: const SunburstPainter(
          color: Color(0xFFFFDB6E),
          center: Alignment(0, 0.1),
        ),
        foregroundPainter: ConfettiPainter(_controller),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 14),
          child: Column(
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  '다 담았어요!',
                  textAlign: TextAlign.center,
                  style: text.displaySmall?.copyWith(
                    color: const Color(0xFFA3210F),
                  ),
                ),
              ),
              Text(
                '장보기 ${widget.count}개 완료',
                textAlign: TextAlign.center,
                style: text.titleMedium?.copyWith(
                  color: const Color(0xFF5A3200),
                ),
              ),
              const SizedBox(height: 8),
              ScaleTransition(
                scale: CurvedAnimation(
                  parent: _controller,
                  curve: const Interval(0, .6, curve: Curves.elasticOut),
                ),
                child: NestArt.scene(
                  NestScene.basket,
                  height: isShort ? 90 : 230,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
