import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/db/sync_providers.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/features/shopping/presentation/sync_notice.dart';
import 'package:nest/features/shopping/presentation/widgets/sync_details_sheet.dart';

/// 동기화 상태 한 줄. 정상이면 자리를 차지하지 않는다.
class SyncStatusBar extends ConsumerWidget {
  const new({this.onlyRejections = false, super.key});

  /// 이 휴대폰 목록은 동기화하지 않지만, 그룹에서 내보내지면 이 목록만 남는다.
  /// 그때도 보내지 못한 변경은 볼 수 있어야 한다.
  final bool onlyRejections;

  static final ButtonStyle _action = TextButton.styleFrom(
    foregroundColor: NestColors.lemon,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = onlyRejections
        ? _rejectionsOf(ref)
        : ref.watch(syncNoticeProvider);
    if (notice == null) return const SizedBox.shrink();
    void openDetails() => unawaited(showSyncDetails(context));
    final (icon, label) = switch (notice.kind) {
      SyncNoticeKind.failed => (Icons.sync_problem, '동기화 문제'),
      SyncNoticeKind.rejected => (Icons.error_outline, '보내지 못한 변경 있음'),
      SyncNoticeKind.receiving => (Icons.cloud_download_outlined, '받는 중'),
      SyncNoticeKind.offline => (Icons.cloud_off_outlined, '오프라인'),
      SyncNoticeKind.uploading => (Icons.cloud_upload_outlined, '보내는 중'),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Material(
        key: const Key('shopping.sync'),
        color: NestColors.night,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Row(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 16),
              // 종류가 바뀔 때만 읽히도록 숫자가 든 글자와 떼어 놓는다.
              child: Semantics(
                container: true,
                liveRegion: true,
                label: label,
                child: Icon(icon, size: 22, color: NestColors.lemon),
              ),
            ),
            Expanded(
              child: InkWell(
                key: const Key('shopping.sync.details'),
                onTap: openDetails,
                child: Semantics(
                  button: true,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: AlignmentDirectional.centerStart,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child: Text(
                      _text(notice),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (notice.kind == SyncNoticeKind.failed)
              TextButton(
                key: const Key('shopping.sync.retry'),
                onPressed: () =>
                    unawaited(ref.read(syncNoticeProvider.notifier).retry()),
                style: _action,
                child: const Text('다시 시도'),
              ),
            if (notice.kind == SyncNoticeKind.rejected)
              TextButton(
                key: const Key('shopping.sync.showRejections'),
                onPressed: openDetails,
                style: _action,
                child: const Text('보기'),
              ),
          ],
        ),
      ),
    );
  }

  static SyncNotice? _rejectionsOf(WidgetRef ref) {
    final count = ref.watch(syncRejectionsProvider).value?.length ?? 0;
    return count > 0 ? (kind: SyncNoticeKind.rejected, count: count) : null;
  }

  static String _text(SyncNotice notice) {
    final count = notice.count;
    final pending = count > 0 ? ' · 보낼 변경 $count개' : '';
    return switch (notice.kind) {
      SyncNoticeKind.failed => '동기화에 문제가 있어요$pending',
      SyncNoticeKind.rejected => '보내지 못한 변경 $count개',
      SyncNoticeKind.receiving => '목록을 받는 중이에요',
      SyncNoticeKind.offline => '오프라인$pending',
      SyncNoticeKind.uploading => '변경 $count개 보내는 중',
    };
  }
}
