import 'package:go_router/go_router.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/features/auth/presentation/account_screen.dart';
import 'package:nest/features/auth/presentation/widgets/signed_in_gate.dart';
import 'package:nest/features/groups/presentation/group_screen.dart';
import 'package:nest/features/groups/presentation/groups_screen.dart';
import 'package:nest/features/shopping/data/drift_list_directory.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/presentation/shopping_list_screen.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_router.g.dart';

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  // 그룹 화면은 장보기를 모르므로 여기서 잇는다.
  Future<void> showList(String groupId) async {
    final directory = await ref.read(listDirectoryProvider.future);
    await directory.select(GroupList(groupId));
  }

  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const ShoppingListScreen(),
        routes: [
          GoRoute(
            path: AppRoutes.groups,
            builder: (context, state) => SignedInGate(
              title: '그룹',
              builder: (_, user, _) =>
                  GroupsScreen(userId: user.userId, onEntered: showList),
            ),
            routes: [
              // ':groupId' 보다 먼저 선언해야 그룹 id 로 읽히지 않는다.
              GoRoute(
                path: 'account',
                builder: (context, state) => const AccountScreen(),
              ),
              GoRoute(
                path: ':groupId',
                builder: (context, state) => SignedInGate(
                  title: '그룹',
                  builder: (_, user, _) => GroupScreen(
                    userId: user.userId,
                    groupId: state.pathParameters['groupId']!,
                    onOpenShopping: showList,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}
