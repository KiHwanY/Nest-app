import 'package:go_router/go_router.dart';
import 'package:nest/core/router/app_routes.dart';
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
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}
