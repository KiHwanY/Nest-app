import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/core/widgets/member_avatar.dart';
import 'package:nest/core/widgets/nest_art.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';

/// 담당자를 한 명 고르거나 비운다.
class AssigneePicker extends StatelessWidget {
  const new({
    required this.members,
    required this.selectedId,
    required this.onChanged,
    super.key,
  });

  final List<ListMember> members;

  /// 지금 구성원이 아니면 없는 것으로 보인다.
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = members.any((m) => m.userId == selectedId)
        ? selectedId
        : null;
    Widget chip(String key, String? userId, String label, Widget face) {
      final isSelected = selected == userId;
      return ChoiceChip(
        key: Key('shopping.assignee.$key'),
        showCheckmark: false,
        backgroundColor: Colors.white,
        selectedColor: NestColors.leafPale,
        side: BorderSide(
          color: isSelected ? NestColors.leaf : NestColors.peachEdge,
          width: 2.5,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
        label: Column(
          spacing: 4,
          children: [
            face,
            // 칩은 폭이 정해져야 여러 줄 높이를 바르게 잰다. 긴 이름은 줄을
            // 바꿔 끝까지 보인다.
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                label,
                softWrap: true,
                maxLines: 8,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: NestColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        selected: isSelected,
        onSelected: (_) => onChanged(userId),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text('누가 살까요?', style: Theme.of(context).textTheme.titleLarge),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final member in members)
              chip(
                member.userId,
                member.userId,
                member.displayName,
                MemberAvatar(
                  userId: member.userId,
                  name: member.displayName,
                  size: 48,
                ),
              ),
            chip(
              'none',
              null,
              '누구나',
              const NestArt('items/basket', width: 48, height: 48),
            ),
          ],
        ),
      ],
    );
  }
}
