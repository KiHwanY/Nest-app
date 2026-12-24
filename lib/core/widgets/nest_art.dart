import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

enum NestScene { shop, basket, house, nest, village, cottage }

/// 장식 그림. 뜻은 곁의 글자가 전하므로 스크린 리더는 읽지 않는다.
class NestArt extends StatelessWidget {
  const new(
    this.path, {
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    super.key,
  });

  new scene(
    NestScene scene, {
    double? width,
    double? height,
    BoxFit fit = BoxFit.contain,
    Alignment alignment = Alignment.center,
    Key? key,
  }) : this(
         'scenes/${scene.name}',
         width: width,
         height: height,
         fit: fit,
         alignment: alignment,
         key: key,
       );

  /// `assets/art/` 아래의 확장자 없는 경로.
  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/art/$path.svg',
    width: width,
    height: height,
    fit: fit,
    alignment: alignment,
    excludeFromSemantics: true,
  );
}
