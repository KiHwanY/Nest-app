import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/features/auth/presentation/auth_messages.dart';
import 'package:nest/features/auth/presentation/auth_notifier.dart';

/// 로그아웃 버튼의 동작을 [builder] 에 준다. 처리 중이면 null 이다. 보내지 못한
/// 변경이 남으면 버릴지 묻는다.
class SignOutAction extends ConsumerStatefulWidget {
  const new({required this.builder, super.key});

  final Widget Function(BuildContext context, VoidCallback? onSignOut) builder;

  @override
  ConsumerState<SignOutAction> createState() => _SignOutActionState();
}

class _SignOutActionState extends ConsumerState<SignOutAction> {
  bool _isBusy = false;

  Future<void> _signOut() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    // 로그아웃하면 이 위젯이 사라지므로 먼저 읽어 둔다.
    final notifier = ref.read(authProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    var result = await notifier.signOut();
    if (!mounted) {
      if (result.unsent > 0) {
        messenger.showSnackBar(
          const SnackBar(content: Text('보내지 못한 변경이 있어 로그아웃하지 않았어요')),
        );
      }
      return;
    }
    if (result.unsent > 0) {
      final shouldDiscard = await showDialog<bool>(
        context: context,
        builder: (_) => _DiscardDialog(unsent: result.unsent),
      );
      if (!mounted) return;
      if (shouldDiscard ?? false) {
        result = await notifier.signOut(discardPending: true);
        if (!mounted) return;
      }
    }
    setState(() => _isBusy = false);
    if (result.failure case final failure?) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _isBusy ? null : () => unawaited(_signOut()));
}

class _DiscardDialog extends StatelessWidget {
  const new({required this.unsent});

  final int unsent;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('보내지 못한 변경 $unsent개가 사라져요'),
    content: const Text('인터넷에 연결된 뒤 로그아웃하면 변경을 먼저 보낼 수 있어요.'),
    actions: [
      TextButton(
        key: const Key('account.signOut.cancel'),
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('취소'),
      ),
      FilledButton(
        key: const Key('account.signOut.discard'),
        onPressed: () => Navigator.of(context).pop(true),
        child: const Text('버리고 로그아웃'),
      ),
    ],
  );
}
