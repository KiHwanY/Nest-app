import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/presentation/shopping_list_notifier.dart';
import 'package:nest/features/shopping/presentation/shopping_messages.dart';
import 'package:nest/features/shopping/presentation/widgets/edit_item_sheet.dart';
import 'package:nest/features/shopping/presentation/widgets/import_card.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';
import 'package:nest/features/shopping/presentation/widgets/status_views.dart';

class ShoppingListView extends ConsumerStatefulWidget {
  const new({required this.list, required this.items, this.group, super.key});

  final ShoppingListRef list;

  /// 이 휴대폰 목록이면 null.
  final GroupListOption? group;

  /// 미완료가 먼저, 완료가 나중에 오도록 정렬된 목록.
  final List<ShoppingItem> items;

  @override
  ConsumerState<ShoppingListView> createState() => _ShoppingListViewState();
}

class _ShoppingListViewState extends ConsumerState<ShoppingListView> {
  /// 삭제했지만 아직 DB 스트림에 반영되지 않은 항목. 밀어서 지운 위젯은 바로
  /// 트리에서 빠져야 하므로 화면에서만 먼저 숨긴다.
  final Set<String> _hiddenIds = {};

  /// 지금 떠 있는 SnackBar 와 그 '실행 취소' 동작.
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _snackBar;
  VoidCallback? _undo;

  ShoppingListNotifier get _notifier =>
      ref.read(shoppingListProvider(widget.list).notifier);

  @override
  void didUpdateWidget(ShoppingListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = {for (final item in widget.items) item.id};
    _hiddenIds.removeWhere((id) => !ids.contains(id));
  }

  void _showMessage(String message, {VoidCallback? onUndo}) {
    // 오류 안내가 떠 있던 '실행 취소' 를 대체해도 되돌릴 수단은 남긴다.
    final undo = onUndo ?? _undo;
    final messenger = ScaffoldMessenger.of(context)..clearSnackBars();
    final snackBar = messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        // 실행 취소가 유일한 복구 수단이므로 스크린 리더를 쓸 때는 저절로
        // 닫지 않는다. 그 외에는 액션이 있어도 시간이 지나면 닫는다.
        persist: undo != null && MediaQuery.accessibleNavigationOf(context),
        action: undo == null
            ? null
            : SnackBarAction(label: '실행 취소', onPressed: undo),
      ),
    );
    _undo = undo;
    _snackBar = snackBar;
    unawaited(
      snackBar.closed.then((_) {
        if (identical(_snackBar, snackBar)) _undo = null;
      }),
    );
  }

  Future<void> _setChecked(ShoppingItem item, {required bool checked}) async {
    final result = await _notifier.setChecked(item.id, checked: checked);
    if (!mounted) return;
    if (result.errorMessage case final message?) _showMessage(message);
  }

  Future<void> _delete(Set<String> ids, String message) async {
    setState(() => _hiddenIds.addAll(ids));
    final result = await _notifier.delete(ids);
    if (!mounted) return;
    if (result.errorMessage case final error?) {
      // 밀어서 지운 위젯이 트리에서 한 번 빠진 뒤에야 다시 보여줄 수 있다.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      setState(() => _hiddenIds.removeAll(ids));
      _showMessage(error);
      return;
    }
    _showMessage(message, onUndo: () => unawaited(_undoDelete(ids)));
  }

  Future<void> _undoDelete(Set<String> ids) async {
    if (!mounted) return;
    _undo = null;
    final result = await _notifier.undoDelete(ids);
    if (!mounted) return;
    if (result.errorMessage case final error?) {
      _showMessage(error, onUndo: () => unawaited(_undoDelete(ids)));
      return;
    }
    setState(() => _hiddenIds.removeAll(ids));
  }

  Future<void> _edit(ShoppingItem item) async {
    final shouldDelete = await showEditItemSheet(context, widget.list, item);
    if (shouldDelete && mounted) await _deleteOne(item);
  }

  Future<void> _deleteOne(ShoppingItem item) =>
      _delete({item.id}, '${item.name} 삭제됨');

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final item in widget.items)
        if (!_hiddenIds.contains(item.id)) item,
    ];
    final group = widget.group;
    final importable = group == null
        ? 0
        : ImportCard.countToOffer(ref, group.groupId);
    final header = group == null || importable == 0
        ? const SizedBox.shrink()
        : ImportCard(
            groupId: group.groupId,
            groupName: group.name,
            count: importable,
          );
    if (items.isEmpty) {
      return ListView(children: [header, const ShoppingEmptyView()]);
    }

    final checked = [
      for (final item in items)
        if (item.isChecked) item,
    ];
    final uncheckedCount = items.length - checked.length;
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: 1 + items.length + (checked.isEmpty ? 0 : 1),
      itemBuilder: (context, position) {
        if (position == 0) return header;
        final index = position - 1;
        if (index == uncheckedCount) {
          return _CheckedHeader(
            count: checked.length,
            onClear: () => _delete({
              for (final item in checked) item.id,
            }, '완료 항목 ${checked.length}개를 비웠어요'),
          );
        }
        final item = items[index < uncheckedCount ? index : index - 1];
        return ShoppingItemTile(
          key: ValueKey(item.id),
          item: item,
          assigneeName: widget.group?.nameOf(item.assigneeId),
          onCheckedChanged: (value) => _setChecked(item, checked: value),
          onTap: () => _edit(item),
          onDismissed: () => _deleteOne(item),
        );
      },
    );
  }
}

class _CheckedHeader extends StatelessWidget {
  const new({required this.count, required this.onClear});

  final int count;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
    child: Row(
      children: [
        Text('완료 $count', style: Theme.of(context).textTheme.titleSmall),
        const Spacer(),
        TextButton(
          key: const Key('shopping.clearChecked'),
          onPressed: onClear,
          child: const Text('비우기'),
        ),
      ],
    ),
  );
}
