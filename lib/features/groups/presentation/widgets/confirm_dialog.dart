import 'package:material_ui/material_ui.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/presentation/group_messages.dart';

/// 확인을 누르면 창 안에서 실행하고, 실패하면 창 안에 이유를 보인다. 성공했을
/// 때만 true. 창이 떠 있는 동안 아래 화면이 사라질 수 있으므로 [action] 은
/// 화면의 `ref` 나 `widget` 을 쓰지 않는다.
Future<bool> confirmAndRun(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required Future<GroupFailure?> Function() action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        action: action,
      ),
    ) ??
    false;

class _ConfirmDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.action,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final Future<GroupFailure?> Function() action;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  bool _isBusy = false;
  GroupFailure? _failure;

  Future<void> _run() async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _failure = null;
    });
    GroupFailure? failure;
    try {
      failure = await widget.action();
    } on Object {
      // 처리 중에는 닫을 수 없으므로 어떤 오류에도 창을 풀어 준다.
      failure = GroupFailure.unknown;
    }
    if (!mounted) return;
    if (failure == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _isBusy = false;
      _failure = failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isBusy,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 16,
          children: [
            Text(widget.message),
            if (_failure case final failure?)
              ErrorLine(failure.message, key: const Key('confirm.error')),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _isBusy ? null : () => Navigator.of(context).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            key: const Key('confirm.submit'),
            onPressed: _isBusy ? null : _run,
            child: Text(_isBusy ? '처리 중…' : widget.confirmLabel),
          ),
        ],
      ),
    );
  }
}

class ErrorLine extends StatelessWidget {
  const new(this.message, {this.color, super.key});

  final String message;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: TextStyle(color: color ?? Theme.of(context).colorScheme.error),
    ),
  );
}
