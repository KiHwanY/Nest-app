import 'package:material_ui/material_ui.dart';

/// 그룹에 들어가면 장보기가 공유된다고 오해하지 않게 한다.
class NotSharedNotice extends StatelessWidget {
  const new({super.key = const Key('groups.notShared')});

  @override
  Widget build(BuildContext context) => const NoticeBox(
    icon: Icons.info_outline,
    text: '장보기 목록은 아직 그룹과 공유되지 않아요. 지금은 이 휴대폰에만 저장돼요.',
  );
}

class NoticeBox extends StatelessWidget {
  const new({required this.icon, required this.text, super.key});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          spacing: 12,
          children: [
            Icon(icon, color: colors.onSurfaceVariant),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}
