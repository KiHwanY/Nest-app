import 'package:material_ui/material_ui.dart';

class ShoppingLoadingView extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

class ShoppingEmptyView extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => const _Message(
    key: Key('shopping.empty'),
    title: '살 물건이 없어요',
    detail: '위에서 추가해 보세요',
  );
}

class ShoppingErrorView extends StatelessWidget {
  const new({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => _Message(
    key: const Key('shopping.error'),
    title: '목록을 불러오지 못했어요',
    action: FilledButton(
      key: const Key('shopping.retry'),
      onPressed: onRetry,
      child: const Text('다시 시도'),
    ),
  );
}

class _Message extends StatelessWidget {
  const new({required this.title, this.detail, this.action, super.key});

  final String title;
  final String? detail;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Text(title, style: textTheme.titleMedium),
            if (detail case final detail?)
              Text(detail, style: textTheme.bodyMedium),
            ?action,
          ],
        ),
      ),
    );
  }
}
