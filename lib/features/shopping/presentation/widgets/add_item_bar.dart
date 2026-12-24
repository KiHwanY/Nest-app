import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/presentation/shopping_list_notifier.dart';
import 'package:nest/features/shopping/presentation/shopping_messages.dart';

class AddItemBar extends ConsumerStatefulWidget {
  const new({required this.list, super.key});

  /// 지금 보이는 목록. 추가를 누른 순간의 목록에 저장한다.
  final ShoppingListRef list;

  @override
  ConsumerState<AddItemBar> createState() => _AddItemBarState();
}

class _AddItemBarState extends ConsumerState<AddItemBar> {
  final _name = TextEditingController();
  final _quantity = TextEditingController();
  final _nameFocus = FocusNode();
  String? _errorText;
  bool _isSaving = false;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    final name = _name.text;
    final quantity = _quantity.text;
    final error = ShoppingItemInput.validate(name: name, quantity: quantity);
    setState(() => _errorText = error?.message);
    _nameFocus.requestFocus();
    if (error != null) return;

    _isSaving = true;
    final result = await ref
        .read(shoppingListProvider(widget.list).notifier)
        .add(ShoppingItemInput.parse(name: name, quantity: quantity));
    _isSaving = false;
    if (!mounted) return;
    if (result.errorMessage case final message?) {
      // SnackBar 로 알리면 떠 있는 '실행 취소' 를 밀어낸다.
      setState(() => _errorText = message);
      return;
    }
    // 저장하는 사이에 새로 입력한 글자는 지우지 않는다.
    if (_name.text == name) _name.clear();
    if (_quantity.text == quantity) _quantity.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Expanded(
            child: TextField(
              key: const Key('shopping.input.name'),
              controller: _name,
              focusNode: _nameFocus,
              maxLength: ShoppingItemInput.maxNameLength,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: '추가할 물건',
                counterText: '',
                errorText: _errorText,
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
              onSubmitted: (_) => _submit(),
            ),
          ),
          SizedBox(
            width: 88,
            child: TextField(
              key: const Key('shopping.input.quantity'),
              controller: _quantity,
              maxLength: ShoppingItemInput.maxQuantityLength,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: '수량',
                counterText: '',
              ),
              onSubmitted: (_) => _submit(),
            ),
          ),
          IconButton(
            key: const Key('shopping.input.add'),
            tooltip: '추가',
            icon: const Icon(Icons.add_circle),
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
