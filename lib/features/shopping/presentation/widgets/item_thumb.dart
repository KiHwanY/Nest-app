import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/nest_art.dart';
import 'package:nest/features/shopping/presentation/item_art.dart';

/// 물건 그림 한 칸. 담으면 한 번 통통 튄다.
class ItemThumb extends StatefulWidget {
  const new({required this.name, required this.isChecked, super.key});

  final String name;
  final bool isChecked;

  @override
  State<ItemThumb> createState() => _ItemThumbState();
}

class _ItemThumbState extends State<ItemThumb>
    with SingleTickerProviderStateMixin {
  static const _backgrounds = [
    Color(0xFFFFD9D3),
    Color(0xFFD3ECFA),
    Color(0xFFDFF3CB),
    Color(0xFFFFE9B8),
    Color(0xFFEBDDF7),
  ];
  static final Animatable<double> _hop = TweenSequence([
    TweenSequenceItem(tween: Tween<double>(begin: 1, end: 1.3), weight: 35),
    TweenSequenceItem(tween: Tween<double>(begin: 1.3, end: 1), weight: 65),
  ]);

  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  @override
  void didUpdateWidget(ItemThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isChecked &&
        !oldWidget.isChecked &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final art = ItemArt.of(widget.name);
    return Opacity(
      opacity: widget.isChecked ? 0.6 : 1,
      child: Container(
        width: 50,
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _backgrounds[art.index % _backgrounds.length],
          borderRadius: BorderRadius.circular(15),
        ),
        child: ScaleTransition(
          scale: _hop.animate(_controller),
          child: NestArt(art.path, width: 40, height: 40),
        ),
      ),
    );
  }
}
