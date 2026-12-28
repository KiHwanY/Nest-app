import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_button_face.dart';
import 'package:nest/core/theme/nest_colors.dart';

/// 간판 글꼴. 굵기가 하나뿐이라 [FontWeight.w400] 으로만 쓴다.
const _signFont = 'BlackHanSans';

ThemeData buildNestTheme() {
  final colors =
      ColorScheme.fromSeed(
        seedColor: NestColors.tomato,
        primary: NestColors.tomato,
        onPrimary: Colors.white,
        secondary: NestColors.leaf,
        onSecondary: Colors.white,
        surface: NestColors.peachPale,
        onSurface: NestColors.ink,
        onSurfaceVariant: NestColors.inkSoft,
        error: const Color(0xFFB3241A),
      ).copyWith(
        surfaceContainerHighest: const Color(0xFFFBE3D8),
        outline: const Color(0xFFB08A7E),
        outlineVariant: NestColors.peachEdge,
      );
  final base = ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: NestColors.cream,
  );
  final text = base.textTheme;
  TextStyle? sign(TextStyle? style, double size) => style?.copyWith(
    fontFamily: _signFont,
    fontWeight: FontWeight.w400,
    fontSize: size,
    height: 1.2,
    letterSpacing: 0,
  );
  RoundedRectangleBorder rounded(double radius) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
  final buttonText = text.labelLarge?.copyWith(
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );
  OutlineInputBorder field(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: color, width: width),
  );

  return base.copyWith(
    textTheme: text.copyWith(
      displaySmall: sign(text.displaySmall, 40),
      headlineMedium: sign(text.headlineMedium, 30),
      headlineSmall: sign(text.headlineSmall, 25),
      titleLarge: sign(text.titleLarge, 22),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
    appBarTheme: const AppBarTheme(
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        // 바탕은 backgroundBuilder 가 그린다.
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        disabledForegroundColor: NestColors.inkSoft,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        shape: rounded(18),
        textStyle: buttonText,
        backgroundBuilder: nestButtonFace,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: NestColors.leafDeep,
        minimumSize: const Size(64, 52),
        side: const BorderSide(color: NestColors.leaf, width: 2),
        shape: rounded(18),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: NestColors.leafDeep,
        textStyle: text.labelLarge?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: Colors.white,
      // 초점이 있으면 라벨이 테두리에 걸쳐 바탕이 두 가지다.
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.error)
              ? colors.error
              : NestColors.leafDeep,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: field(NestColors.peachEdge, 2),
      enabledBorder: field(NestColors.peachEdge, 2),
      focusedBorder: field(NestColors.leaf, 2.5),
      errorBorder: field(colors.error, 2),
      focusedErrorBorder: field(colors.error, 2.5),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const CircleBorder(),
      side: const BorderSide(color: NestColors.leaf, width: 2.5),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? NestColors.leaf
            : const Color(0xFFF0FAF3),
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: rounded(20),
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: text.titleMedium?.copyWith(
        color: NestColors.ink,
        fontSize: 16,
        fontWeight: FontWeight.w700,
      ),
      selectedColor: NestColors.leafDeep,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: NestColors.peachPale,
      dragHandleColor: Color(0xFFD9A896),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: NestColors.peachPale,
      shape: rounded(28),
      titleTextStyle: sign(
        text.titleLarge,
        22,
      )?.copyWith(color: NestColors.ink),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: NestColors.ink,
      actionTextColor: NestColors.lemon,
      shape: rounded(16),
    ),
    dividerTheme: const DividerThemeData(color: NestColors.peachEdge),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: NestColors.tomato,
    ),
  );
}
