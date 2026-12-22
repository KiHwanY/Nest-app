import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/pop_if_current.dart';
import 'package:nest/core/widgets/single_field_form.dart';
import 'package:nest/features/groups/domain/invite_code.dart';
import 'package:nest/features/groups/presentation/group_messages.dart';
import 'package:nest/features/groups/presentation/groups_notifier.dart';
import 'package:nest/features/groups/presentation/widgets/group_notices.dart';

/// 참여한 그룹의 id 를 돌려주며 닫힌다. 목록에 아직 없으면 null.
class JoinGroupForm extends ConsumerWidget {
  const new({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleFieldForm(
      fieldKey: const Key('join.code'),
      submitKey: const Key('join.submit'),
      label: '초대 코드 8자리',
      submitLabel: '참여',
      textCapitalization: TextCapitalization.characters,
      header: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [Text('그룹 소유자에게 받은 코드를 입력해 주세요.'), NotSharedNotice()],
      ),
      onSubmit: (value) async {
        final code = InviteCode.tryParse(value);
        if (code == null) return '코드 8자리를 확인해 주세요';
        final result = await ref
            .read(groupsProvider(userId).notifier)
            .join(code);
        if (result.failure == null && context.mounted) {
          popIfCurrent(context, result.refreshed ? result.value : null);
        }
        return result.failure?.message;
      },
    );
  }
}
