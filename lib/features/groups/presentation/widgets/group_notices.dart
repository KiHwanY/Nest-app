import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';

class NoticeBox extends StatelessWidget {
  const new({required this.icon, required this.text, super.key});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: NestColors.leafPale,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          spacing: 12,
          children: [
            Icon(icon, color: NestColors.leafDeep),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}
