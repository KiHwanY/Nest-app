import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/single_field_form.dart';
import 'package:nest/features/auth/domain/email_address.dart';
import 'package:nest/features/auth/presentation/auth_messages.dart';
import 'package:nest/features/auth/presentation/auth_notifier.dart';

class CodeForm extends ConsumerWidget {
  const new({required this.email, required this.onChangeEmail, super.key});

  static const codeLength = 6;

  final EmailAddress email;
  final VoidCallback onChangeEmail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleFieldForm(
      key: const ValueKey('code'),
      fieldKey: const Key('auth.code'),
      submitKey: const Key('auth.submit'),
      label: '6자리 코드',
      submitLabel: '로그인',
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      maxLength: codeLength,
      header: Text('${email.value} 로 받은 코드를 입력해 주세요.'),
      onSubmit: (code) async {
        if (code.length != codeLength) return '코드 6자리를 입력해 주세요';
        final failure = await ref
            .read(authProvider.notifier)
            .verifyCode(email, code);
        return failure?.message;
      },
      footerBuilder: (_) => Column(
        children: [
          _ResendButton(email: email),
          TextButton(
            key: const Key('auth.changeEmail'),
            onPressed: onChangeEmail,
            child: const Text('다른 이메일 쓰기'),
          ),
        ],
      ),
    );
  }
}

/// 서버가 60초 안의 재요청을 거부하므로 그동안 남은 시간을 보여 준다.
class _ResendButton extends ConsumerStatefulWidget {
  const new({required this.email});

  final EmailAddress email;

  @override
  ConsumerState<_ResendButton> createState() => _ResendButtonState();
}

class _ResendButtonState extends ConsumerState<_ResendButton> {
  static const _waitSeconds = 60;

  Timer? _timer;
  int _remaining = 0;
  bool _isSending = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _startWaiting();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startWaiting() {
    _timer?.cancel();
    _remaining = _waitSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _remaining--);
      if (_remaining <= 0) timer.cancel();
    });
  }

  Future<void> _resend() async {
    setState(() => _isSending = true);
    final failure = await ref
        .read(authProvider.notifier)
        .sendCode(widget.email);
    if (!mounted) return;
    setState(() {
      _isSending = false;
      _message = failure?.message ?? '코드를 다시 보냈어요';
      if (failure == null) _startWaiting();
    });
  }

  @override
  Widget build(BuildContext context) {
    final canSend = _remaining <= 0 && !_isSending;
    return Column(
      children: [
        TextButton(
          key: const Key('auth.resend'),
          onPressed: canSend ? _resend : null,
          child: Text(_remaining > 0 ? '코드 다시 받기 ($_remaining초)' : '코드 다시 받기'),
        ),
        if (_message case final message?)
          Semantics(liveRegion: true, child: Text(message)),
      ],
    );
  }
}
