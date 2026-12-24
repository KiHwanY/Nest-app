import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/db/sync_providers.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/presentation/shopping_list_notifier.dart';
import 'package:nest/features/shopping/presentation/shopping_lists_notifier.dart';
import 'package:nest/features/shopping/presentation/widgets/add_item_bar.dart';
import 'package:nest/features/shopping/presentation/widgets/list_switcher.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_list_view.dart';
import 'package:nest/features/shopping/presentation/widgets/status_views.dart';
import 'package:nest/features/shopping/presentation/widgets/sync_status_bar.dart';

class ShoppingListScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(shoppingListsProvider);
    ref.listen(shoppingListsProvider.select((lists) => lists.value?.current), (
      previous,
      next,
    ) {
      // '실행 취소' 는 보던 목록의 것이다.
      if (previous != null && previous != next) {
        ScaffoldMessenger.of(context).clearSnackBars();
      }
    });
    return Scaffold(
      key: const Key('shopping.screen'),
      appBar: AppBar(
        title: switch (lists.value) {
          final lists? when lists.groups.isNotEmpty => ListSwitcher(
            lists: lists,
          ),
          _ => const Text('장보기'),
        },
        actions: [
          IconButton(
            key: const Key('shopping.openGroups'),
            tooltip: '그룹',
            icon: const Icon(Icons.group_outlined),
            onPressed: () => context.go(AppRoutes.groups),
          ),
        ],
      ),
      body: SafeArea(
        child: switch (lists) {
          AsyncValue(isLoading: true, hasError: true) ||
          AsyncLoading() => const ShoppingLoadingView(),
          AsyncError() => ShoppingErrorView(
            onRetry: ref.read(shoppingListsProvider.notifier).retry,
          ),
          AsyncData(:final value) => Column(
            children: [
              if (value.isLost) const LostListNotice(),
              SyncStatusBar(onlyRejections: value.current is DeviceList),
              // 목록이 바뀌어도 입력하던 글자가 남도록 같은 위젯을 쓴다.
              AddItemBar(key: const Key('shopping.input'), list: value.current),
              const Divider(height: 1),
              Expanded(
                child: _Items(list: value.current, group: value.currentGroup),
              ),
            ],
          ),
        },
      ),
    );
  }
}

class _Items extends ConsumerWidget {
  const new({required this.list, required this.group});

  final ShoppingListRef list;
  final GroupListOption? group;

  bool _isReceiving(WidgetRef ref) =>
      list is GroupList &&
      ref.watch(
        syncStateProvider.select((sync) => sync.value?.hasSynced != true),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(
    shoppingListProvider(list),
  )) {
    AsyncValue(isLoading: true, hasError: true) ||
    AsyncLoading() => const ShoppingLoadingView(),
    AsyncError() => ShoppingErrorView(
      onRetry: ref.read(shoppingListProvider(list).notifier).retry,
    ),
    // 다 받기 전에는 "살 물건이 없어요" 라고 단정할 수 없다.
    AsyncData(value: []) when _isReceiving(ref) => const ShoppingLoadingView(),
    AsyncData(:final value) => ShoppingListView(
      key: ValueKey(list),
      list: list,
      group: group,
      items: value,
    ),
  };
}
