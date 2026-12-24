import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/core/widgets/nest_art.dart';
import 'package:nest/core/widgets/raised_card.dart';
import 'package:nest/core/widgets/scene_banner.dart';
import 'package:nest/core/widgets/single_field_form.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/presentation/widgets/group_name_form.dart';
import 'package:nest/features/groups/presentation/widgets/groups_body.dart';
import 'package:nest/features/groups/presentation/widgets/join_group_form.dart';

class GroupsScreen extends StatelessWidget {
  const new({required this.userId, required this.onEntered, super.key});

  final String userId;

  /// 만들거나 참여한 그룹의 장보기를 보게 한다.
  final Future<void> Function(String groupId) onEntered;

  /// 만들거나 참여한 그룹이 목록에 있으면 상세로 간다.
  Future<void> _openForm(BuildContext context, Widget form) async {
    final groupId = await showFormSheet<String>(context, (_) => form);
    if (groupId == null) return;
    await onEntered(groupId);
    if (context.mounted) {
      context.go(AppRoutes.group(groupId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final buttons = [
      FilledButton.icon(
        key: const Key('groups.create'),
        onPressed: () =>
            unawaited(_openForm(context, CreateGroupForm(userId: userId))),
        icon: const Icon(Icons.add),
        label: const Text('그룹 만들기'),
      ),
      OutlinedButton.icon(
        key: const Key('groups.join'),
        onPressed: () =>
            unawaited(_openForm(context, JoinGroupForm(userId: userId))),
        icon: const Icon(Icons.login),
        label: const Text('코드로 참여'),
      ),
    ];
    return Scaffold(
      key: const Key('groups.screen'),
      appBar: AppBar(
        backgroundColor: NestColors.dusk,
        foregroundColor: Colors.white,
        title: const Text('그룹'),
        actions: [
          IconButton(
            key: const Key('groups.openAccount'),
            tooltip: '계정',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.go(AppRoutes.account),
          ),
        ],
      ),
      body: SafeArea(
        child: GroupsBody(
          userId: userId,
          scene: SceneBanner(
            size: const Size(320, 180),
            child: NestArt.scene(NestScene.village),
          ),
          builder: (groups) => [
            if (groups.isEmpty)
              const Padding(
                key: Key('groups.empty'),
                padding: EdgeInsets.symmetric(vertical: 32),
                child: _NoGroups(),
              ),
            for (final group in groups) _GroupTile(group: group),
            const SizedBox(height: 16),
            ...buttons.expand((button) => [button, const SizedBox(height: 8)]),
          ],
        ),
      ),
    );
  }
}

class _NoGroups extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      spacing: 6,
      children: [
        Text(
          '아직 그룹이 없어요',
          textAlign: TextAlign.center,
          style: text.headlineSmall,
        ),
        Text(
          '우리집을 만들거나, 받은 코드로 들어가세요',
          textAlign: TextAlign.center,
          style: text.bodyLarge,
        ),
      ],
    );
  }
}

class _GroupTile extends StatelessWidget {
  const new({required this.group});

  final Group group;

  @override
  Widget build(BuildContext context) {
    return RaisedCard(
      child: ListTile(
        key: Key('groups.item.${group.id}'),
        contentPadding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
        leading: NestArt.scene(NestScene.cottage, width: 46),
        title: Text(group.name),
        subtitle: Text(
          [
            '구성원 ${group.members.length}명',
            if (group.myRole == GroupRole.owner) '내가 소유자',
          ].join(' · '),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.go(AppRoutes.group(group.id)),
      ),
    );
  }
}
