import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/core/widgets/nest_art.dart';
import 'package:nest/core/widgets/scene_banner.dart';

/// 로그인 화면의 둥지와 앱 이름.
class NestSceneBanner extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => SceneBanner(
    size: const Size(320, 346),
    maxHeightFactor: .42,
    child: Stack(
      children: [
        Positioned.fill(child: NestArt.scene(NestScene.nest)),
        Positioned(
          left: 0,
          right: 0,
          top: 2,
          child: ExcludeSemantics(
            child: Text(
              'Nest',
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: Theme.of(context).textTheme.displaySmall
                  ?.copyWith(fontSize: 54, color: NestColors.tomatoShade),
            ),
          ),
        ),
      ],
    ),
  );
}
