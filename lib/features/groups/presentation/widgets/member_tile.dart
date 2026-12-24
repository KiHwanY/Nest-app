import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/member_avatar.dart';
import 'package:nest/core/widgets/raised_card.dart';
import 'package:nest/features/groups/domain/group.dart';

enum MemberAction { makeOwner, remove }

class MemberTile extends StatelessWidget {
  const new({
    required this.member,
    required this.isMe,
    required this.onAction,
    super.key,
  });

  final GroupMember member;
  final bool isMe;

  /// null 이면 관리할 수 없는 구성원이다.
  final ValueChanged<MemberAction>? onAction;

  @override
  Widget build(BuildContext context) {
    final labels = [if (member.role == GroupRole.owner) '소유자', if (isMe) '나'];
    return RaisedCard(
      child: ListTile(
        key: Key('group.member.${member.userId}'),
        contentPadding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        leading: MemberAvatar(userId: member.userId, name: member.displayName),
        title: Text(member.displayName),
        subtitle: labels.isEmpty ? null : Text(labels.join(' · ')),
        trailing: onAction == null
            ? null
            : PopupMenuButton<MemberAction>(
                key: Key('group.member.menu.${member.userId}'),
                tooltip: '${member.displayName} 관리',
                onSelected: onAction,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    key: Key('group.member.makeOwner'),
                    value: MemberAction.makeOwner,
                    child: Text('소유권 넘기기'),
                  ),
                  PopupMenuItem(
                    key: Key('group.member.remove'),
                    value: MemberAction.remove,
                    child: Text('내보내기'),
                  ),
                ],
              ),
      ),
    );
  }
}
