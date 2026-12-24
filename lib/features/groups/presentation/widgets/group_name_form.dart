import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/pop_if_current.dart';
import 'package:nest/core/widgets/single_field_form.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/presentation/group_messages.dart';
import 'package:nest/features/groups/presentation/groups_notifier.dart';

/// 만든 그룹의 id 를 돌려주며 닫힌다. 목록에 아직 없으면 null.
class CreateGroupForm extends ConsumerStatefulWidget {
  const new({required this.userId, super.key});

  final String userId;

  @override
  ConsumerState<CreateGroupForm> createState() => _CreateGroupFormState();
}

class _CreateGroupFormState extends ConsumerState<CreateGroupForm> {
  /// 응답을 받지 못해 다시 보내도 그룹이 두 개 생기지 않게 유지한다.
  NewGroupIds? _ids;

  Future<GroupFailure?> _create(GroupName name) async {
    final notifier = ref.read(groupsProvider(widget.userId).notifier);
    final ids = _ids ??= await notifier.newGroupIds();
    final result = await notifier.create(name, ids);
    if (result.failure == null && mounted) {
      popIfCurrent(context, result.hasArrived ? ids.groupId : null);
    }
    return result.failure;
  }

  @override
  Widget build(BuildContext context) =>
      _GroupNameField(submitLabel: '만들기', onSubmit: _create);
}

class RenameGroupForm extends ConsumerWidget {
  const new({required this.userId, required this.group, super.key});

  final String userId;
  final Group group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _GroupNameField(
      submitLabel: '저장',
      initialValue: group.name,
      onSubmit: (name) async {
        final result = await ref
            .read(groupsProvider(userId).notifier)
            .rename(group.id, name);
        if (result.failure == null && context.mounted) {
          popIfCurrent<void>(context);
        }
        return result.failure;
      },
    );
  }
}

class _GroupNameField extends StatelessWidget {
  const new({
    required this.submitLabel,
    required this.onSubmit,
    this.initialValue = '',
  });

  final String submitLabel;
  final String initialValue;
  final Future<GroupFailure?> Function(GroupName name) onSubmit;

  @override
  Widget build(BuildContext context) {
    return SingleFieldForm(
      fieldKey: const Key('groupName.field'),
      submitKey: const Key('groupName.submit'),
      label: '그룹 이름',
      submitLabel: submitLabel,
      initialValue: initialValue,
      maxLength: GroupName.maxLength,
      onSubmit: (value) async {
        final name = GroupName.tryParse(value);
        if (name == null) return '그룹 이름을 1~30자로 입력해 주세요';
        return (await onSubmit(name))?.message;
      },
    );
  }
}
