import 'package:material_ui/material_ui.dart';

class CheckedHeader extends StatelessWidget {
  const new({required this.count, required this.onClear, super.key});

  final int count;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 6, bottom: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            '완료 $count',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        TextButton(
          key: const Key('shopping.clearChecked'),
          onPressed: onClear,
          child: const Text('비우기'),
        ),
      ],
    ),
  );
}
