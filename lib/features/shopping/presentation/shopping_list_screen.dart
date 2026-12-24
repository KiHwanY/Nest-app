import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/db/sync_providers.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/presentation/shopping_list_notifier.dart';
import 'package:nest/features/shopping/presentation/shopping_lists_notifier.dart';
import 'package:nest/features/shopping/presentation/widgets/add_item_bar.dart';
import 'package:nest/features/shopping/presentation/widgets/list_switcher.dart';
import 'package:nest/features/shopping/presentation/widgets/shop_header.dart';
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
      if (previous == null || previous == next) return;
      // '실행 취소' 는 보던 목록의 것이다.
      ScaffoldMessenger.of(context).clearSnackBars();
      final scroll = PrimaryScrollController.maybeOf(context);
      if (scroll?.hasClients ?? false) scroll!.jumpTo(0);
    });
    return Scaffold(
      key: const Key('shopping.screen'),
      backgroundColor: NestColors.peach,
      body: CustomScrollView(
        key: const Key('shopping.scroll'),
        // iOS 에서 상태 표시줄을 누르면 맨 위로 간다.
        primary: true,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          ShopHeader(
            sign: switch (lists.value) {
              final lists? when lists.groups.isNotEmpty => ListSwitcher(
                lists: lists,
              ),
              _ => const Text('장보기'),
            },
            isTyping: MediaQuery.viewInsetsOf(context).bottom > 0,
            onOpenGroups: () => context.go(AppRoutes.groups),
          ),
          ...switch (lists) {
            AsyncValue(isLoading: true, hasError: true) ||
            AsyncLoading() => const [_Fill(ShoppingLoadingView())],
            AsyncError() => [
              _Fill(
                ShoppingErrorView(
                  onRetry: ref.read(shoppingListsProvider.notifier).retry,
                ),
              ),
            ],
            AsyncData(:final value) => [
              // 목록을 내려도 동기화 상태는 보인다.
              PinnedHeaderSliver(
                child: ColoredBox(
                  color: NestColors.peach,
                  child: SafeArea(
                    top: false,
                    bottom: false,
                    child: Column(
                      children: [
                        if (value.isLost) const LostListNotice(),
                        SyncStatusBar(
                          onlyRejections: value.current is DeviceList,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverSafeArea(
                top: false,
                bottom: false,
                sliver: SliverPadding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                  sliver: _Items(
                    list: value.current,
                    group: value.currentGroup,
                  ),
                ),
              ),
            ],
          },
        ],
      ),
      // 목록이 바뀌어도 입력하던 글자가 남도록 같은 위젯을 쓴다.
      bottomNavigationBar: switch (lists) {
        AsyncData(:final value) => AddItemBar(
          key: const Key('shopping.input'),
          list: value.current,
        ),
        _ => null,
      },
    );
  }
}

class _Fill extends StatelessWidget {
  const new(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      SliverFillRemaining(hasScrollBody: false, child: child);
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
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(shoppingListProvider(list))) {
        AsyncValue(isLoading: true, hasError: true) ||
        AsyncLoading() => const _Fill(ShoppingLoadingView()),
        AsyncError() => _Fill(
          ShoppingErrorView(
            onRetry: ref.read(shoppingListProvider(list).notifier).retry,
          ),
        ),
        // 다 받기 전에는 "살 물건이 없어요" 라고 단정할 수 없다.
        AsyncData(value: []) when _isReceiving(ref) => const _Fill(
          ShoppingLoadingView(),
        ),
        AsyncData(:final value) => ShoppingListView(
          key: ValueKey(list),
          list: list,
          group: group,
          items: value,
        ),
      };
}
