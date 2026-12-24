import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/db/sync_providers.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/core/widgets/single_field_form.dart';
import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/auth/domain/email_address.dart';
import 'package:nest/features/auth/presentation/auth_messages.dart';
import 'package:nest/features/auth/presentation/auth_notifier.dart';
import 'package:nest/features/auth/presentation/widgets/code_form.dart';
import 'package:nest/features/auth/presentation/widgets/nest_scene_banner.dart';

class SignInView extends ConsumerStatefulWidget {
  const new({required this.expired, super.key});

  final bool expired;

  @override
  ConsumerState<SignInView> createState() => _SignInViewState();
}

class _SignInViewState extends ConsumerState<SignInView> {
  static const _invalidEmail = '이메일 주소를 확인해 주세요';

  String _lastInput = '';
  EmailAddress? _codeSentTo;

  Future<String?> _sendCode(String input) async {
    final email = EmailAddress.tryParse(input);
    if (email == null) return _invalidEmail;
    final failure = await ref.read(authProvider.notifier).sendCode(email);
    if (failure == AuthFailure.rateLimited) {
      return '${failure!.message}. 이미 받은 코드가 있으면 아래에서 입력할 수 있어요';
    }
    if (failure != null) return failure.message;
    _enterCode(input, email);
    return null;
  }

  void _enterCode(String input, EmailAddress email) {
    if (!mounted) return;
    setState(() {
      _lastInput = input;
      _codeSentTo = email;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_codeSentTo case final email?) {
      return CodeForm(
        email: email,
        onChangeEmail: () => setState(() => _codeSentTo = null),
      );
    }
    final sync = ref.watch(syncStateProvider).value;
    final kept = (sync?.isSuspended ?? false) ? sync!.pendingRecords : 0;
    return SingleFieldForm(
      key: const ValueKey('email'),
      fieldKey: const Key('auth.email'),
      submitKey: const Key('auth.submit'),
      label: '이메일',
      scene: const NestSceneBanner(),
      // 바로 키보드를 띄우면 그림과 안내가 가려진다.
      autofocus: false,
      submitLabel: '코드 받기',
      initialValue: _lastInput,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(
            widget.expired ? '다시 만나서 반가워요' : '함께 사는 살림,\n한 둥지에 모아요',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text(
            widget.expired
                ? "다시 로그인해 주세요. '이 휴대폰' 장보기 목록은 그대로 있어요."
                : '이메일로 받은 6자리 코드로 로그인해요. 로그인하지 않아도 장보기 목록은 '
                      '계속 쓸 수 있어요.',
          ),
          if (kept > 0)
            Text(
              '다른 계정으로 로그인하면 이전 계정이 보내지 못한 변경 $kept개가 지워져요.',
              key: const Key('auth.keptChanges'),
            ),
        ],
      ),
      onSubmit: _sendCode,
      footerBuilder: (controller) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final email = EmailAddress.tryParse(controller.text);
          return Column(
            children: [
              TextButton(
                key: const Key('auth.haveCode'),
                onPressed: email == null
                    ? null
                    : () => _enterCode(controller.text, email),
                child: const Text('이미 코드를 받았어요'),
              ),
              TextButton(
                key: const Key('auth.skip'),
                onPressed: () => context.go(AppRoutes.home),
                child: const Text('로그인 없이 장보기'),
              ),
            ],
          );
        },
      ),
    );
  }
}
