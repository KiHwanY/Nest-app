import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/db/sync_providers.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/presentation/shopping_messages.dart';
import 'package:nest/features/shopping/presentation/sync_notice.dart';
import 'package:nest/sync/sync_engine.dart';

Future<void> showSyncDetails(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _SyncDetailsSheet(),
    );

/// 마지막 동기화 시각, 보낼 변경 수, 서버가 받지 않은 항목.
class _SyncDetailsSheet extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_SyncDetailsSheet> createState() => _SyncDetailsSheetState();
}

class _SyncDetailsSheetState extends ConsumerState<_SyncDetailsSheet> {
  /// 마지막으로 담지 못한 항목.
  String? _failedId;

  Future<void> _keep(String recordId, ShoppingItemInput item) async {
    final notifier = ref.read(syncNoticeProvider.notifier);
    final isKept = await notifier.keepOnDevice(recordId, item);
    if (mounted) setState(() => _failedId = isKept ? null : recordId);
  }

  @override
  Widget build(BuildContext context) {
    // 상태 줄이 사라져도 시트가 열린 동안에는 명령을 쓸 수 있어야 한다.
    ref.watch(syncNoticeProvider);
    final notifier = ref.read(syncNoticeProvider.notifier);
    final sync = ref.watch(syncStateProvider).value;
    final rejections =
        ref.watch(syncRejectionsProvider).value ?? const <SyncRejection>[];
    return ListView(
      key: const Key('shopping.sync.sheet'),
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        ListTile(
          title: const Text('마지막 동기화'),
          subtitle: Text(_formatTime(sync?.lastSyncedAt)),
        ),
        ListTile(
          title: const Text('보낼 변경'),
          subtitle: Text('${sync?.pendingRecords ?? 0}개'),
          trailing: switch (sync?.phase) {
            SyncPhase.offline || SyncPhase.failed => TextButton(
              key: const Key('shopping.sync.sheet.retry'),
              onPressed: () => unawaited(notifier.retry()),
              child: const Text('다시 시도'),
            ),
            _ => null,
          },
        ),
        if (rejections.isNotEmpty) ...[
          const Divider(),
          ListTile(
            title: Text('보내지 못한 변경 ${rejections.length}개'),
            subtitle: const Text('서버가 받지 않아 다른 구성원에게 보이지 않아요'),
            trailing: TextButton(
              key: const Key('shopping.sync.dismissAll'),
              onPressed: () => unawaited(
                notifier.dismiss({for (final r in rejections) r.recordId}),
              ),
              child: const Text('모두 확인'),
            ),
          ),
          for (final rejection in rejections) ...[
            ListTile(
              key: Key('shopping.sync.rejection.${rejection.recordId}'),
              title: Text(rejection.title),
              subtitle: Text(
                rejection.recordId == _failedId
                    ? '담지 못했어요. 다시 시도해 주세요'
                    : rejection.message,
              ),
            ),
            if (rejection.addedItem case final item?)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  key: Key('shopping.sync.keep.${rejection.recordId}'),
                  onPressed: () => unawaited(_keep(rejection.recordId, item)),
                  child: const Text("'이 휴대폰' 목록에 담기"),
                ),
              ),
          ],
        ],
      ],
    );
  }

  static String _formatTime(DateTime? time) {
    if (time == null) return '아직 없어요';
    final local = time.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${local.month}월 ${local.day}일 '
        '${two(local.hour)}:${two(local.minute)}';
  }
}
