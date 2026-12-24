import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/db/sync_providers.dart';
import 'package:nest/features/auth/presentation/auth_messages.dart';
import 'package:nest/features/auth/presentation/auth_notifier.dart';

/// 되돌릴 수 없으므로 "삭제" 를 직접 입력해야 버튼이 켜진다.
class DeleteAccountDialog extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<DeleteAccountDialog> {
  static const _confirmation = '삭제';

  final _controller = TextEditingController();
  bool _isBusy = false;
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _isBusy = true;
      _errorText = null;
    });
    final failure = await ref.read(authProvider.notifier).deleteAccount();
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _isBusy = false;
      _errorText = failure.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final unsent = ref.watch(syncStateProvider).value?.pendingRecords ?? 0;
    return AlertDialog(
      scrollable: true,
      title: const Text('계정을 삭제할까요?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          const Text(
            '되돌릴 수 없어요. 내가 소유한 그룹은 가장 오래된 구성원에게 넘어가고, 혼자인 '
            "그룹은 삭제돼요. '이 휴대폰' 장보기 목록은 남아요.",
          ),
          if (unsent > 0) Text('보내지 못한 변경 $unsent개도 사라져요.'),
          TextField(
            key: const Key('account.delete.confirm'),
            controller: _controller,
            enabled: !_isBusy,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: '확인하려면 "$_confirmation" 입력',
              errorText: _errorText,
              errorMaxLines: 3,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isBusy ? null : () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => FilledButton(
            key: const Key('account.delete.submit'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: !_isBusy && _controller.text.trim() == _confirmation
                ? _delete
                : null,
            child: Text(_isBusy ? '삭제 중…' : '계정 삭제'),
          ),
        ),
      ],
    );
  }
}
