import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/nest_art.dart';
import 'package:nest/core/widgets/scene_banner.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/presentation/groups_notifier.dart';
import 'package:nest/features/groups/presentation/widgets/group_notices.dart';

/// 목록과 상세의 공통 본문. 이 계정의 그룹을 한 번도 받지 못했으면 [builder] 를
/// 부르지 않아 "그룹 없음" 으로 보이지 않는다.
class GroupsBody extends ConsumerWidget {
  const new({
    required this.userId,
    required this.builder,
    this.scene,
    super.key,
  });

  final String userId;
  final List<Widget> Function(List<Group> groups) builder;

  /// 내용 위에 화면 폭을 채우는 그림.
  final Widget? scene;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(groupsProvider(userId));
    final sync =
        ref.watch(groupSyncProvider(userId)).value ?? GroupSync.receiving;
    void retry() =>
        unawaited(ref.read(groupsProvider(userId).notifier).retry());
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (scene case final scene? when SceneBanner.fits(context)) scene,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ref.watch(unseenGroupChangeProvider(userId)))
                  const NoticeBox(
                    key: Key('groups.notice'),
                    icon: Icons.cloud_done_outlined,
                    text: '변경됐어요. 곧 목록에 나타나요.',
                  ),
                ...switch (groups) {
                  AsyncValue(isLoading: true, hasError: true) ||
                  AsyncLoading() => const [_Progress()],
                  AsyncError() => [
                    _Retry(message: '그룹 정보를 불러오지 못했어요', onRetry: retry),
                  ],
                  AsyncData() when sync == GroupSync.receiving => const [
                    _Progress(),
                  ],
                  AsyncData() when sync != GroupSync.ready => [
                    _Retry(message: '그룹 정보를 아직 받지 못했어요', onRetry: retry),
                  ],
                  AsyncData(:final value) => builder(value),
                },
              ],
            ),
          ),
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
        const NestArt('faces/bird', height: 96),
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
