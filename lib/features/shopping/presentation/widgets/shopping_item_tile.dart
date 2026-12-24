import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/core/widgets/raised_card.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/presentation/buyer_text.dart';
import 'package:nest/features/shopping/presentation/widgets/item_thumb.dart';
import 'package:nest/features/shopping/presentation/widgets/quantity_tag.dart';

class ShoppingItemTile extends StatelessWidget {
  const new({
    required this.item,
    required this.onCheckedChanged,
    required this.onTap,
    required this.onDismissed,
    this.assigneeName,
    this.isShared = false,
    super.key,
  });

  /// 이보다 큰 글자에서는 이름이 좁아지지 않게 수량을 아래 줄로 내린다.
  static const _largeText = 1.3;

  final ShoppingItem item;
  final String? assigneeName;

  /// 그룹 목록이면 담당자가 없을 때도 안내한다.
  final bool isShared;
  final ValueChanged<bool> onCheckedChanged;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  String? get _status {
    if (item.isChecked) {
      return [
        if (assigneeName case final name?) '담당 $name',
        '담았어요',
      ].join(' · ');
    }
    return switch (assigneeName) {
      final name? => buyerText(name),
      null => isShared ? '누구든 사 주세요' : null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLarge = MediaQuery.textScalerOf(context).scale(1) > _largeText;
    final tag = switch (item.quantity) {
      final quantity? => QuantityTag(quantity),
      null => null,
    };
    final status = _status;
    final hasTagBelow = isLarge && tag != null;
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.error,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Icon(Icons.delete_outline, color: Colors.white),
            ),
          ),
        ),
      ),
      onDismissed: (_) => onDismissed(),
      child: RaisedCard(
        color: item.isChecked ? const Color(0xFFFBEFE8) : Colors.white,
        isRaised: !item.isChecked,
        child: ListTile(
          key: Key('shopping.item.${item.id}'),
          contentPadding: const EdgeInsets.fromLTRB(9, 3, 5, 3),
          horizontalTitleGap: 12,
          leading: ItemThumb(name: item.name, isChecked: item.isChecked),
          title: Text(
            item.name,
            style: item.isChecked
                ? const TextStyle(
                    color: NestColors.inkSoft,
                    decoration: TextDecoration.lineThrough,
                  )
                : null,
          ),
          subtitle: status == null && !hasTagBelow
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    if (status != null) Text(status),
                    if (hasTagBelow) tag,
                  ],
                ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            // 키운 체크박스가 수량을 누른 것까지 받지 않게 띄운다.
            spacing: 9,
            children: [
              if (tag != null && !isLarge)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 96),
                  child: tag,
                ),
              Transform.scale(
                scale: 1.4,
                child: Checkbox(
                  value: item.isChecked,
                  semanticLabel: [
                    item.name,
                    ?item.quantity,
                    if (assigneeName case final name?) '담당 $name',
                  ].join(', '),
                  onChanged: (checked) => onCheckedChanged(checked ?? false),
                ),
              ),
            ],
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}
