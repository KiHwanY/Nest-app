import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/presentation/groups_notifier.dart';
import 'package:nest/features/groups/presentation/widgets/group_notices.dart';

/// 목록과 상세의 공통 본문. 들어올 때, 맨 위에 있는 채 앱으로 돌아올 때,
/// 당길 때 새로 받는다. 서버의 정보를 한 번도 받지 못했으면 [builder] 를 부르지
/// 않아 "그룹 없음" 으로 보이지 않는다.
class GroupsBody extends ConsumerStatefulWidget {
  const new({required this.userId, required this.builder, super.key});

  final String userId;
  final List<Widget> Function(List<Group> groups) builder;

  @override
  ConsumerState<GroupsBody> createState() => _GroupsBodyState();
}

class _GroupsBodyState extends ConsumerState<GroupsBody> {
  late final AppLifecycleListener _lifecycle;

  GroupsNotifier get _notifier =>
      ref.read(groupsProvider(widget.userId).notifier);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (ModalRoute.of(context)?.isCurrent ?? false) {
          unawaited(_notifier.refresh());
        }
      },
    );
    unawaited(_notifier.refresh());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(groupsProvider(widget.userId));
    final refresh =
        ref.watch(groupRefreshProvider(widget.userId)).value ??
        GroupRefresh.idle;
    final hasUnseenChange = ref.watch(unseenGroupChangeProvider(widget.userId));
    final isStale =
        refresh == GroupRefresh.offline || refresh == GroupRefresh.failed;
    return RefreshIndicator(
      onRefresh: () => _notifier.refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (hasUnseenChange)
            const NoticeBox(
              key: Key('groups.notice'),
              icon: Icons.cloud_done_outlined,
              text: '변경됐어요. 목록은 연결되면 갱신돼요.',
            )
          else if (isStale && (groups.value?.isNotEmpty ?? false))
            NoticeBox(
              key: const Key('groups.stale'),
              icon: Icons.cloud_off_outlined,
              text: refresh == GroupRefresh.offline
                  ? '오프라인이에요. 마지막으로 받은 정보예요.'
                  : '새로 받지 못했어요. 마지막으로 받은 정보예요.',
            ),
          ...switch (groups) {
            AsyncValue(isLoading: true, hasError: true) ||
            AsyncLoading() => const [_Progress()],
            AsyncError() => [
              _Retry(message: '그룹 정보를 불러오지 못했어요', onRetry: _notifier.retry),
            ],
            AsyncData(value: []) when isStale => [
              _Retry(message: '그룹 정보를 아직 받지 못했어요', onRetry: _notifier.retry),
            ],
            AsyncData(value: []) when refresh != GroupRefresh.done => const [
              _Progress(),
            ],
            AsyncData(:final value) => widget.builder(value),
          },
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(48),
    child: Center(
      child: CircularProgressIndicator(semanticsLabel: '그룹 정보를 받는 중'),
    ),
  );
}

class _Retry extends StatelessWidget {
  const new({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 48),
    child: Column(
      spacing: 16,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(message, textAlign: TextAlign.center),
        ),
        FilledButton(
          key: const Key('groups.retry'),
          onPressed: onRetry,
          child: const Text('다시 시도'),
        ),
      ],
    ),
  );
}
