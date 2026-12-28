import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';

/// 아래 두께가 보이는 버튼 바탕. 누르면 눌린 만큼 두께가 얇아진다.
Widget nestButtonFace(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) => _face(context, states, child, isDanger: false);

/// 되돌릴 수 없는 일의 버튼. 더 어둡다.
Widget nestDangerButtonFace(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) => _face(context, states, child, isDanger: true);

Widget _face(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child, {
  required bool isDanger,
}) {
  final isDisabled = states.contains(WidgetState.disabled);
  final isPressed = states.contains(WidgetState.pressed);
  return DecoratedBox(
    decoration: BoxDecoration(
      color: isDisabled
          ? const Color(0xFFD9BFB5)
          : isDanger
          ? const Color(0xFF4E0D07)
          : NestColors.tomatoDeep,
      borderRadius: BorderRadius.circular(18),
    ),
    child: AnimatedPadding(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 80),
      // 높이는 그대로 두어 아래 내용이 움직이지 않는다.
      padding: isPressed
          ? const EdgeInsets.only(top: 3, bottom: 1)
          : const EdgeInsets.only(bottom: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isDisabled ? const Color(0xFFEBD8CF) : null,
          gradient: isDisabled
              ? null
              : LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isDanger
                      ? const [Color(0xFF93200F), NestColors.tomatoShade]
                      : const [NestColors.tomato, Color(0xFFC42A1C)],
                ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: child,
      ),
    ),
  );
}
