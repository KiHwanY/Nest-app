import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/auth/presentation/auth_notifier.dart';
import 'package:nest/features/auth/presentation/widgets/account_view.dart';
import 'package:nest/features/auth/presentation/widgets/auth_message_view.dart';
import 'package:nest/features/auth/presentation/widgets/display_name_form.dart';
import 'package:nest/features/auth/presentation/widgets/sign_in_view.dart';

/// 로그인 → 이름 입력 → 계정 정보. 어느 화면을 보일지는 상태가 정한다.
class AccountScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      key: const Key('account.screen'),
      appBar: AppBar(title: const Text('계정')),
      body: SafeArea(
        child: switch (ref.watch(authProvider)) {
          AsyncValue(isLoading: true, hasError: true) ||
          AsyncLoading() => const Center(child: CircularProgressIndicator()),
          AsyncError() => AuthMessageView(
            message: '계정 정보를 불러오지 못했어요',
            onRetry: ref.read(authProvider.notifier).retry,
          ),
          AsyncData(value: AuthUnavailable()) => const AuthMessageView(
            message: '이 빌드에는 서버 설정이 없어요',
          ),
          AsyncData(value: SignedOut(:final expired)) => SignInView(
            expired: expired,
          ),
          AsyncData(value: SignedIn(:final userId, :final email)) =>
            _SignedInBody(key: ValueKey(userId), email: email),
        },
      ),
    );
  }
}

class _SignedInBody extends ConsumerWidget {
  const new({required this.email, super.key});

  final String email;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refresh = ref.watch(profileRefreshProvider);
    final name = ref.watch(displayNameProvider);
    if (name.value case final name?) {
      return AccountView(name: name, email: email);
    }
    // 서버에 이름이 있는지 확인하기 전에 새로 입력받으면 기존 이름을 덮어쓴다.
    if (refresh.isLoading || name.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (refresh.hasError || name.hasError) {
      return AuthMessageView(
        message: '이름을 불러오지 못했어요',
        onRetry: () => ref
          ..invalidate(profileRefreshProvider)
          ..invalidate(displayNameProvider),
        showSignOut: true,
      );
    }
    return const DisplayNameForm();
  }
}
