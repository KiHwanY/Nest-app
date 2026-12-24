import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/presentation/group_messages.dart';
import 'package:nest/features/groups/presentation/groups_notifier.dart';
import 'package:nest/features/groups/presentation/widgets/confirm_dialog.dart';

/// 소유자만 보는 초대 코드. 코드는 저장하지 않고, 누를 때 서버에서 받는다.
class InviteCard extends ConsumerStatefulWidget {
  const new({
    required this.userId,
    required this.groupId,
    required this.invite,
    required this.onChanged,
    super.key,
  });

  final String userId;
  final String groupId;

  /// 보여 줄 코드. 구성원을 내보내면 코드가 취소되므로 상위 화면이 가진다.
  final Invite? invite;
  final ValueChanged<Invite?> onChanged;

  @override
  ConsumerState<InviteCard> createState() => InviteCardState();
}

/// 집 그림의 빈 창문도 [show] 를 부른다.
class InviteCardState extends ConsumerState<InviteCard> {
  static final ButtonStyle _action = TextButton.styleFrom(
    foregroundColor: NestColors.onLemon,
  );

  bool _isBusy = false;
  bool _isCopied = false;
  GroupFailure? _failure;

  GroupsNotifier get _notifier =>
      ref.read(groupsProvider(widget.userId).notifier);

  @override
  void didUpdateWidget(InviteCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.invite != widget.invite) _isCopied = false;
  }

  Future<void> show() async {
    if (_isBusy || widget.invite != null) return;
    setState(() {
      _isBusy = true;
      _failure = null;
    });
    final result = await _notifier.getInvite(widget.groupId);
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _failure = result.failure;
    });
    if (result.value case final invite?) widget.onChanged(invite);
  }

  Future<void> _copy(Invite invite) async {
    await Clipboard.setData(ClipboardData(text: invite.code.formatted));
    if (mounted) setState(() => _isCopied = true);
  }

  Future<void> _renew(GroupsNotifier notifier, String groupId) => confirmAndRun(
    context,
    title: '새 코드를 만들까요?',
    message: '지금 코드는 바로 쓸 수 없게 돼요.',
    confirmLabel: '새로 만들기',
    action: () async {
      final result = await notifier.getInvite(groupId, renew: true);
      if (result.value case final invite? when mounted) {
        widget.onChanged(invite);
      }
      return result.failure;
    },
  );

  Future<void> _revoke(GroupsNotifier notifier, String groupId) =>
      confirmAndRun(
        context,
        title: '코드를 취소할까요?',
        message: '지금 코드로는 더 이상 참여할 수 없어요. 이미 참여한 사람은 그대로예요.',
        confirmLabel: '코드 취소',
        action: () async {
          final result = await notifier.revokeInvite(groupId);
          if (result.failure == null && mounted) widget.onChanged(null);
          return result.failure;
        },
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [NestColors.lemonPale, NestColors.honey],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(color: NestColors.honeyShade, offset: Offset(0, 4)),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        textStyle: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: NestColors.onLemon),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Text(
                '빈 창문에 가족을 초대하세요',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: NestColors.onLemon),
              ),
              if (widget.invite case final invite?)
                ..._code(invite)
              else ...[
                const Text('코드를 받은 사람은 7일 안에 참여할 수 있어요.'),
                FilledButton(
                  key: const Key('group.invite.show'),
                  onPressed: _isBusy ? null : show,
                  child: Text(_isBusy ? '처리 중…' : '초대 코드 보기'),
                ),
              ],
              if (_failure case final failure?)
                ErrorLine(
                  failure.message,
                  color: NestColors.tomatoShade,
                  key: const Key('group.invite.error'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _code(Invite invite) {
    final expiresAt = invite.expiresAt.toLocal();
    return [
      SizedBox(
        width: double.infinity,
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              container: true,
              // 단어로 읽지 않고 한 글자씩 읽게 한다.
              label: '초대 코드 ${invite.code.value.split('').join(' ')}',
              excludeSemantics: true,
              child: Text(
                invite.code.formatted,
                key: const Key('group.invite.code'),
                // 간판 글꼴은 8과 0, B 를 헷갈리기 쉬워 코드에는 쓰지 않는다.
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: NestColors.onLemon,
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
            ),
            FilledButton.icon(
              key: const Key('group.invite.copy'),
              onPressed: () => unawaited(_copy(invite)),
              icon: const Icon(Icons.copy),
              label: const Text('복사'),
            ),
          ],
        ),
      ),
      Text(
        '${expiresAt.month}월 ${expiresAt.day}일까지 · '
        '${invite.remainingUses}명 더 참여할 수 있어요',
      ),
      if (_isCopied) Semantics(liveRegion: true, child: const Text('복사했어요')),
      Wrap(
        spacing: 8,
        children: [
          TextButton(
            key: const Key('group.invite.renew'),
            style: _action,
            onPressed: () => unawaited(_renew(_notifier, widget.groupId)),
            child: const Text('새 코드 만들기'),
          ),
          TextButton(
            key: const Key('group.invite.revoke'),
            style: _action,
            onPressed: () => unawaited(_revoke(_notifier, widget.groupId)),
            child: const Text('코드 취소'),
          ),
        ],
      ),
    ];
  }
}
