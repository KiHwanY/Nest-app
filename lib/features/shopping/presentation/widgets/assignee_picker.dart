import 'package:material_ui/material_ui.dart';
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
    Widget chip(String key, String? userId, String label) => ChoiceChip(
      key: Key('shopping.assignee.$key'),
      // 칩은 기본으로 한 줄에서 자르므로, 긴 이름은 줄을 바꿔 끝까지 보인다.
      label: Text(label, softWrap: true, maxLines: 5),
      selected: selected == userId,
      onSelected: (_) => onChanged(userId),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text('담당자', style: Theme.of(context).textTheme.labelLarge),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            chip('none', null, '없음'),
            for (final member in members)
              chip(member.userId, member.userId, member.displayName),
          ],
        ),
      ],
    );
  }
}
