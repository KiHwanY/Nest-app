import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';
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
    const plain = InputDecoration(
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      counterText: '',
      errorMaxLines: 3,
    );
    return ColoredBox(
      color: NestColors.peach,
      child: SafeArea(
        top: false,
        minimum: EdgeInsets.fromLTRB(
          12,
          4,
          12,
          10 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: NestColors.peachEdge, width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x338A2A1A),
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 5, 6, 5),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('shopping.input.name'),
                    controller: _name,
                    focusNode: _nameFocus,
                    maxLength: ShoppingItemInput.maxNameLength,
                    textInputAction: TextInputAction.done,
                    decoration: plain.copyWith(
                      labelText: '추가할 물건',
                      errorText: _errorText,
                    ),
                    onChanged: (_) {
                      if (_errorText != null) setState(() => _errorText = null);
                    },
                    onSubmitted: (_) => _submit(),
                  ),
                ),
                const SizedBox(
                  height: 32,
                  child: VerticalDivider(width: 1, thickness: 1.5),
                ),
                SizedBox(
                  width: 84,
                  child: TextField(
                    key: const Key('shopping.input.quantity'),
                    controller: _quantity,
                    maxLength: ShoppingItemInput.maxQuantityLength,
                    textInputAction: TextInputAction.done,
                    decoration: plain.copyWith(labelText: '수량'),
                    onSubmitted: (_) => _submit(),
                  ),
                ),
                IconButton.filled(
                  key: const Key('shopping.input.add'),
                  tooltip: '추가',
                  iconSize: 28,
                  icon: const Icon(Icons.add),
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
