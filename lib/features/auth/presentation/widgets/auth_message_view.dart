import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/nest_art.dart';
import 'package:nest/features/auth/presentation/widgets/sign_out_flow.dart';

class AuthMessageView extends StatelessWidget {
  const new({
    required this.message,
    this.onRetry,
    this.showSignOut = false,
    super.key,
  });

  final String message;
  final VoidCallback? onRetry;
  final bool showSignOut;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            const NestArt('faces/bird', height: 110),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (onRetry != null)
              FilledButton(
                key: const Key('auth.retry'),
                onPressed: onRetry,
                child: const Text('다시 시도'),
              ),
            if (showSignOut)
              SignOutAction(
                builder: (_, onSignOut) => TextButton(
                  key: const Key('account.signOut'),
                  onPressed: onSignOut,
                  child: Text(onSignOut == null ? '로그아웃하는 중…' : '로그아웃'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
