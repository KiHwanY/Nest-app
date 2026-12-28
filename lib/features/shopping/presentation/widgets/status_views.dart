import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/nest_art.dart';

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
    art: NestArt('items/basket', height: 130),
    title: '살 물건이 없어요',
    detail: '아래에서 추가해 보세요',
  );
}

class ShoppingErrorView extends StatelessWidget {
  const new({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => _Message(
    key: const Key('shopping.error'),
    art: const NestArt('faces/bird', height: 110),
    title: '목록을 불러오지 못했어요',
    action: FilledButton(
      key: const Key('shopping.retry'),
      onPressed: onRetry,
      child: const Text('다시 시도'),
    ),
  );
}

class _Message extends StatelessWidget {
  const new({
    required this.art,
    required this.title,
    this.detail,
    this.action,
    super.key,
  });

  final Widget art;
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
            art,
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall,
            ),
            if (detail case final detail?)
              Text(
                detail,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge,
              ),
            ?action,
          ],
        ),
      ),
    );
  }
}
