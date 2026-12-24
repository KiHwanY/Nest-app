import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/nest_art.dart';
import 'package:nest/core/widgets/sunburst.dart';
import 'package:nest/features/shopping/presentation/item_art.dart';

/// 고치는 물건의 큰 그림. 이름을 바꾸면 그림도 따라 바뀐다.
class ItemHero extends StatelessWidget {
  const new({required this.name, super.key});

  static const _minHeight = 700.0;

  final TextEditingController name;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // 키보드가 뜨거나 화면이 낮으면 입력칸에 자리를 내준다.
    if (media.viewInsets.bottom > 0 || media.size.height < _minHeight) {
      return const SizedBox.shrink();
    }
    return SizedBox(
      height: 160,
      width: double.infinity,
      child: CustomPaint(
        painter: const SunburstPainter(color: Color(0xFFF4614E)),
        child: ListenableBuilder(
          listenable: name,
          builder: (context, _) {
            final path = ItemArt.of(name.text).path;
            return Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: const Alignment(-.72, .6),
                  child: NestArt(path, height: 58),
                ),
                Align(
                  alignment: const Alignment(.74, .5),
                  child: NestArt(path, height: 62),
                ),
                Align(
                  alignment: const Alignment(0, -.6),
                  child: NestArt(path, height: 128),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
