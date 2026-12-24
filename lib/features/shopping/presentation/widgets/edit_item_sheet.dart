import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/domain/shopping_repository.dart';
import 'package:nest/features/shopping/presentation/shopping_list_notifier.dart';
import 'package:nest/features/shopping/presentation/shopping_lists_notifier.dart';
import 'package:nest/features/shopping/presentation/shopping_messages.dart';
import 'package:nest/features/shopping/presentation/widgets/assignee_picker.dart';

/// 사용자가 삭제를 고르면 true 를 돌려준다. 실제 삭제와 실행 취소는 목록이
/// 처리한다.
Future<bool> showEditItemSheet(
  BuildContext context,
  ShoppingListRef list,
  ShoppingItem item,
) async {
  final shouldDelete = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _EditItemSheet(list: list, item: item),
  );
  return shouldDelete ?? false;
}

class _EditItemSheet extends ConsumerStatefulWidget {
  const new({required this.list, required this.item});

  final ShoppingListRef list;

  final ShoppingItem item;

  @override
  ConsumerState<_EditItemSheet> createState() => _EditItemSheetState();
}

class _EditItemSheetState extends ConsumerState<_EditItemSheet> {
  late final _name = TextEditingController(text: widget.item.name);
  late final _quantity = TextEditingController(text: widget.item.quantity);
  String? _error;
  bool _isSaving = false;

  /// 직접 고른 담당자. 건드리지 않았으면 null 이라, 그사이 다른 사람이 바꾼
  /// 담당자를 덮지 않는다.
  AssigneeChange? _assignee;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final name = _name.text;
    final quantity = _quantity.text;
    final inputError = ShoppingItemInput.validate(
      name: name,
      quantity: quantity,
    );
    setState(() => _error = inputError?.message);
    if (inputError != null) return;

    _isSaving = true;
    final notifier = ref.read(shoppingListProvider(widget.list).notifier);
    final result = await notifier.edit(
      widget.item,
      ShoppingItemInput.parse(name: name, quantity: quantity),
      assignee: _assignee,
    );
    _isSaving = false;
    if (!mounted) return;
    if (result.errorMessage case final message?) {
      setState(() => _error = message);
      return;
    }
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final group = switch (widget.list) {
      GroupList(:final groupId) =>
        ref
            .watch(shoppingListsProvider)
            .value
            ?.groups
            .where((group) => group.groupId == groupId)
            .firstOrNull,
      DeviceList() => null,
    };
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          TextField(
            key: const Key('shopping.edit.name'),
            controller: _name,
            maxLength: ShoppingItemInput.maxNameLength,
            decoration: InputDecoration(
              labelText: '이름',
              counterText: '',
              errorText: _error,
            ),
          ),
          TextField(
            key: const Key('shopping.edit.quantity'),
            controller: _quantity,
            maxLength: ShoppingItemInput.maxQuantityLength,
            decoration: const InputDecoration(labelText: '수량', counterText: ''),
            onSubmitted: (_) => _save(),
          ),
          if (group != null)
            AssigneePicker(
              members: group.members,
              selectedId: switch (_assignee) {
                final chosen? => chosen.userId,
                null => widget.item.assigneeId,
              },
              // 처음 값으로 되돌리면 건드리지 않은 것과 같다.
              onChanged: (userId) => setState(
                () => _assignee = userId == widget.item.assigneeId
                    ? null
                    : (userId: userId),
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                key: const Key('shopping.edit.delete'),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('삭제'),
              ),
              FilledButton(
                key: const Key('shopping.edit.save'),
                onPressed: _save,
                child: const Text('저장'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
