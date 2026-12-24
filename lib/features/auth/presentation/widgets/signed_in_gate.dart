import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/auth/presentation/auth_notifier.dart';
import 'package:nest/features/auth/presentation/widgets/auth_message_view.dart';
import 'package:nest/features/auth/presentation/widgets/display_name_form.dart';
import 'package:nest/features/auth/presentation/widgets/sign_in_view.dart';

/// 로그인하고 이름까지 정한 사용자에게만 [builder] 의 화면을 보인다. 그 전에는
/// 같은 자리에서 로그인과 이름 입력을 진행한다.
class SignedInGate extends ConsumerWidget {
  const new({required this.title, required this.builder, super.key});

  final String title;
  final Widget Function(BuildContext context, SignedIn user, String name)
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(authProvider)) {
      AsyncValue(isLoading: true, hasError: true) ||
      AsyncLoading() => _page(const _Loading()),
      AsyncError() => _page(
        AuthMessageView(
          message: '계정 정보를 불러오지 못했어요',
          onRetry: ref.read(authProvider.notifier).retry,
        ),
      ),
      AsyncData(value: AuthUnavailable()) => _page(
        const AuthMessageView(message: '이 빌드에는 서버 설정이 없어요'),
      ),
      AsyncData(value: SignedOut(:final expired)) => _page(
        SignInView(expired: expired),
      ),
      AsyncData(value: final SignedIn user) => _signedIn(context, ref, user),
    };
  }

  Widget _signedIn(BuildContext context, WidgetRef ref, SignedIn user) {
    final refresh = ref.watch(profileRefreshProvider);
    final name = ref.watch(displayNameProvider);
    if (name.value case final name?) {
      return KeyedSubtree(
        key: ValueKey(user.userId),
        child: builder(context, user, name),
      );
    }
    // 서버에 이름이 있는지 확인하기 전에 새로 입력받으면 기존 이름을 덮어쓴다.
    if (refresh.isLoading || name.isLoading) return _page(const _Loading());
    if (refresh.hasError || name.hasError) {
      return _page(
        AuthMessageView(
          message: '이름을 불러오지 못했어요',
          onRetry: () => ref
            ..invalidate(profileRefreshProvider)
            ..invalidate(displayNameProvider),
          showSignOut: true,
        ),
      );
    }
    return _page(DisplayNameForm(key: ValueKey(user.userId)));
  }

  Widget _page(Widget child) => Scaffold(
    key: const Key('auth.gate'),
    appBar: AppBar(
      title: Text(title),
      backgroundColor: NestColors.dawn,
      foregroundColor: NestColors.onDawn,
    ),
    body: SafeArea(child: child),
  );
}

class _Loading extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}
