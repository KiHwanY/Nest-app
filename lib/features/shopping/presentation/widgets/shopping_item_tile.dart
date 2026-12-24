import 'package:material_ui/material_ui.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';

class ShoppingItemTile extends StatelessWidget {
  const new({
    required this.item,
    required this.onCheckedChanged,
    required this.onTap,
    required this.onDismissed,
    this.assigneeName,
    super.key,
  });

  final ShoppingItem item;
  final String? assigneeName;
  final ValueChanged<bool> onCheckedChanged;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = item.isChecked
        ? TextStyle(
            color: theme.colorScheme.onSurfaceVariant,
            decoration: TextDecoration.lineThrough,
          )
        : null;
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: ColoredBox(
        color: theme.colorScheme.errorContainer,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Icon(
              Icons.delete_outline,
              color: theme.colorScheme.onErrorContainer,
            ),
          ),
        ),
      ),
      onDismissed: (_) => onDismissed(),
      child: ListTile(
        key: Key('shopping.item.${item.id}'),
        leading: Checkbox(
          value: item.isChecked,
          semanticLabel: [
            item.name,
            ?item.quantity,
            if (assigneeName case final name?) '담당 $name',
          ].join(', '),
          onChanged: (checked) => onCheckedChanged(checked ?? false),
        ),
        title: Text(item.name, style: style),
        subtitle: switch (assigneeName) {
          final name? => Text('담당 $name'),
          null => null,
        },
        trailing: switch (item.quantity) {
          final quantity? => ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Text(
              quantity,
              style: theme.textTheme.bodyMedium?.merge(style),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          null => null,
        },
        onTap: onTap,
      ),
    );
  }
}
