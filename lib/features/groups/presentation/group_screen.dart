import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/core/widgets/single_field_form.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/presentation/groups_notifier.dart';
import 'package:nest/features/groups/presentation/widgets/confirm_dialog.dart';
import 'package:nest/features/groups/presentation/widgets/group_name_form.dart';
import 'package:nest/features/groups/presentation/widgets/groups_body.dart';
import 'package:nest/features/groups/presentation/widgets/invite_card.dart';
import 'package:nest/features/groups/presentation/widgets/member_tile.dart';

class GroupScreen extends ConsumerStatefulWidget {
  const new({
    required this.userId,
    required this.groupId,
    required this.onOpenShopping,
    super.key,
  });

  final String userId;
  final String groupId;
  final Future<void> Function(String groupId) onOpenShopping;

  @override
  ConsumerState<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends ConsumerState<GroupScreen> {
  Invite? _invite;

  GroupsNotifier get _notifier =>
      ref.read(groupsProvider(widget.userId).notifier);

  Group? _find(List<Group>? groups) =>
      groups?.where((group) => group.id == widget.groupId).firstOrNull;

  Future<void> _onMemberAction(GroupMember member, MemberAction action) async {
    final name = member.displayName;
    final notifier = _notifier;
    final groupId = widget.groupId;
    final isDone = await switch (action) {
      MemberAction.makeOwner => confirmAndRun(
        context,
        title: '$name님에게 소유권을 넘길까요?',
        message: '초대, 내보내기, 그룹 삭제는 새 소유자만 할 수 있어요.',
        confirmLabel: '넘기기',
        action: () async {
          final result = await notifier.transferOwnership(
            groupId,
            member.userId,
          );
          return result.failure;
        },
      ),
      MemberAction.remove => confirmAndRun(
        context,
        title: '$name님을 내보낼까요?',
        message: '지금 초대 코드도 취소돼요. 다시 참여하려면 새 코드가 필요해요.',
        confirmLabel: '내보내기',
        action: () async {
          final result = await notifier.removeMember(groupId, member.userId);
          return result.failure;
        },
      ),
    };
    if (isDone && mounted) setState(() => _invite = null);
  }

  /// 성공하면 그룹이 목록에서 사라져 아래 내용이 먼저 바뀔 수 있으므로, 이동은
  /// 사라지지 않는 이 화면이 맡는다.
  Future<void> _exit(Group group, {required bool isOwner}) async {
    final notifier = _notifier;
    final isDone = await confirmAndRun(
      context,
      title: isOwner ? '그룹을 삭제할까요?' : '그룹에서 나갈까요?',
      message: isOwner
          ? '되돌릴 수 없어요. 구성원 모두 이 그룹을 볼 수 없게 돼요.'
          : '다시 참여하려면 초대 코드가 필요해요.',
      confirmLabel: isOwner ? '삭제' : '나가기',
      action: () async =>
          (isOwner
                  ? await notifier.delete(group.id)
                  : await notifier.leave(group.id))
              .failure,
    );
    if (isDone && mounted) context.go(AppRoutes.groups);
  }

  Future<void> _openShopping() async {
    await widget.onOpenShopping(widget.groupId);
    if (mounted) context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final group = _find(ref.watch(groupsProvider(widget.userId)).value);
    return Scaffold(
      key: const Key('group.screen'),
      appBar: AppBar(
        title: Text(group?.name ?? '그룹'),
        actions: [
          if (group != null && group.myRole == GroupRole.owner)
            IconButton(
              key: const Key('group.rename'),
              tooltip: '이름 변경',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => unawaited(
                showFormSheet<void>(
                  context,
                  (_) => RenameGroupForm(userId: widget.userId, group: group),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: GroupsBody(
          userId: widget.userId,
          builder: (groups) => switch (_find(groups)) {
            null => const [_Gone()],
            final group => _details(group),
          },
        ),
      ),
    );
  }

  List<Widget> _details(Group group) {
    final isOwner = group.myRole == GroupRole.owner;
    final error = Theme.of(context).colorScheme.error;
    return [
      ListTile(
        key: const Key('group.openShopping'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.shopping_cart_outlined),
        title: const Text('장보기 열기'),
        subtitle: Text("'${group.name}' 장보기를 함께 써요"),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => unawaited(_openShopping()),
      ),
      if (isOwner) ...[
        const SizedBox(height: 8),
        InviteCard(
          userId: widget.userId,
          groupId: group.id,
          invite: _invite,
          onChanged: (invite) => setState(() => _invite = invite),
        ),
      ],
      const SizedBox(height: 24),
      Text(
        '구성원 ${group.members.length}명',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      for (final member in group.members)
        MemberTile(
          member: member,
          isMe: member.userId == widget.userId,
          onAction: isOwner && member.userId != widget.userId
              ? (action) => unawaited(_onMemberAction(member, action))
              : null,
        ),
      const Divider(),
      if (isOwner && group.members.length > 1)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text('나가려면 먼저 소유권을 넘겨 주세요'),
        ),
      ListTile(
        key: Key(isOwner ? 'group.delete' : 'group.leave'),
        contentPadding: EdgeInsets.zero,
        iconColor: error,
        textColor: error,
        leading: Icon(isOwner ? Icons.delete_outline : Icons.logout),
        title: Text(isOwner ? '그룹 삭제' : '그룹 나가기'),
        onTap: () => unawaited(_exit(group, isOwner: isOwner)),
      ),
    ];
  }
}

class _Gone extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => Padding(
    key: const Key('group.gone'),
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      spacing: 16,
      children: [
        const Text(
          '이 그룹을 볼 수 없어요. 나갔거나 삭제된 그룹이에요.',
          textAlign: TextAlign.center,
        ),
        FilledButton(
          onPressed: () => context.go(AppRoutes.groups),
          child: const Text('그룹 목록으로'),
        ),
      ],
    ),
  );
}
