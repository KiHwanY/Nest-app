import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/features/shopping/presentation/shopping_list_notifier.dart';
import 'package:nest/features/shopping/presentation/widgets/add_item_bar.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_list_view.dart';
import 'package:nest/features/shopping/presentation/widgets/status_views.dart';

class ShoppingListScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(shoppingListProvider);
    return Scaffold(
      key: const Key('shopping.screen'),
      appBar: AppBar(
        title: const Text('장보기'),
        actions: [
          IconButton(
            key: const Key('shopping.openAccount'),
            tooltip: '계정',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.go('/${AppRoutes.account}'),
          ),
        ],
      ),
      body: SafeArea(
        child: switch (state) {
          AsyncValue(isLoading: true, hasError: true) ||
          AsyncLoading() => const ShoppingLoadingView(),
          AsyncError() => ShoppingErrorView(
            onRetry: ref.read(shoppingListProvider.notifier).retry,
          ),
          AsyncData(:final value) => Column(
            children: [
              const AddItemBar(),
              const Divider(height: 1),
              Expanded(child: ShoppingListView(items: value)),
            ],
          ),
        },
      ),
    );
  }
}
