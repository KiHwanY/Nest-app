import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/backend/sync_connection.dart';
import 'package:nest/core/router/app_router.dart';

class NestApp extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 어느 화면에 있든 로그인 상태를 따라 동기화한다.
    ref.watch(syncConnectionProvider);
    return MaterialApp.router(
      title: 'Nest',
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
