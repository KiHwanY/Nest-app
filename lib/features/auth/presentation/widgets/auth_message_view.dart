import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/features/auth/presentation/auth_notifier.dart';

class AuthMessageView extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null)
              FilledButton(
                key: const Key('auth.retry'),
                onPressed: onRetry,
                child: const Text('다시 시도'),
              ),
            if (showSignOut)
              TextButton(
                key: const Key('account.signOut'),
                onPressed: () =>
                    unawaited(ref.read(authProvider.notifier).signOut()),
                child: const Text('로그아웃'),
              ),
          ],
        ),
      ),
    );
  }
}
