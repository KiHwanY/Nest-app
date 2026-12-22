import 'package:go_router/go_router.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/features/auth/presentation/account_screen.dart';
import 'package:nest/features/shopping/presentation/shopping_list_screen.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_router.g.dart';

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const ShoppingListScreen(),
        routes: [
          GoRoute(
            path: AppRoutes.account,
            builder: (context, state) => const AccountScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}
