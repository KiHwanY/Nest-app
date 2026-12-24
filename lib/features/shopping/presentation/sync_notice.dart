import 'dart:async';
import 'dart:developer' as developer;

import 'package:nest/core/db/sync_providers.dart';
import 'package:nest/features/shopping/data/drift_shopping_repository.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sync_notice.g.dart';

/// 한 번에 하나만 보이며, 먼저 적힌 것이 우선이다.
enum SyncNoticeKind { failed, rejected, receiving, offline, uploading }

/// `count` 는 [SyncNoticeKind.rejected] 이면 거부된 항목 수, 아니면 보낼 항목
/// 수다.
typedef SyncNotice = ({SyncNoticeKind kind, int count});

/// 상태 줄에 보일 것. 정상이면 null. 잠깐 끊기거나 금방 끝나는 전송은 보이지
/// 않는다.
@riverpod
class SyncNoticeNotifier extends _$SyncNoticeNotifier {
  static const _offlineDelay = Duration(seconds: 5);
  static const _uploadDelay = Duration(seconds: 2);

  final _offline = _Lasting(_offlineDelay);
  final _uploading = _Lasting(_uploadDelay);
  final Set<String> _kept = {};

  @override
  SyncNotice? build() {
    void update() => state = _read();
    ref
      ..listen(syncStateProvider, (_, _) => update())
      ..listen(syncRejectionsProvider, (_, _) => update())
      ..onDispose(() {
        _offline.cancel();
        _uploading.cancel();
      });
    _offline.onElapsed = update;
    _uploading.onElapsed = update;
    return _read();
  }

  SyncNotice? _read() {
    final sync = ref.read(syncStateProvider).value;
    final rejected = ref.read(syncRejectionsProvider).value?.length ?? 0;
    if (sync == null) return null;
    final pending = sync.pendingRecords;
    final phase = sync.phase;
    // 토큰 갱신을 기다리거나 다시 시도하는 동안에는 connecting 이다. 오래 걸리면
    // 사용자에게는 오프라인과 같다. 처음 받는 중이면 "받는 중" 이라고 보인다.
    final isOffline = _offline.update(
      isActive:
          phase == SyncPhase.offline ||
          (phase == SyncPhase.connecting &&
              (sync.hasSynced || _offline.isActive)),
    );
    final isUploading = _uploading.update(
      isActive: phase == SyncPhase.online && pending > 0,
    );
    if (phase == SyncPhase.failed) {
      return (kind: SyncNoticeKind.failed, count: pending);
    }
    if (rejected > 0) return (kind: SyncNoticeKind.rejected, count: rejected);
    if (!sync.hasSynced && !isOffline) {
      return (kind: SyncNoticeKind.receiving, count: pending);
    }
    if (isOffline) return (kind: SyncNoticeKind.offline, count: pending);
    if (isUploading) return (kind: SyncNoticeKind.uploading, count: pending);
    return null;
  }

  Future<void> retry() => _run((engine) => engine.restart());

  Future<void> dismiss(Set<String> recordIds) =>
      _run((engine) => engine.dismissRejections(recordIds));

  /// 거부된 추가를 이 휴대폰 목록에 담는다. 담은 뒤에야 기록을 지운다. 실패하면
  /// false 다. 화면이 바뀌기 전에 또 눌러도 한 번만 담는다.
  Future<bool> keepOnDevice(String recordId, ShoppingItemInput item) async {
    if (!_kept.add(recordId)) return true;
    final isKept = await _run((engine) async {
      final device = await ref.read(
        shoppingRepositoryProvider(const DeviceList()).future,
      );
      await device.add(item);
      await engine.dismissRejections({recordId});
    });
    if (!isKept) _kept.remove(recordId);
    return isKept;
  }

  Future<bool> _run(Future<void> Function(SyncEngine engine) command) async {
    try {
      await command(await ref.read(syncEngineProvider.future));
      return true;
    } on Object catch (error) {
      developer.log('동기화 명령 실패: ${error.runtimeType}', name: 'sync');
      return false;
    }
  }
}

/// 상태가 [_delay] 동안 이어졌는지 센다.
final class _Lasting {
  new(this._delay);

  final Duration _delay;
  void Function()? onElapsed;
  Timer? _timer;
  bool _hasElapsed = false;

  bool get isActive => _hasElapsed || _timer != null;

  bool update({required bool isActive}) {
    if (!isActive) {
      cancel();
    } else if (!this.isActive) {
      _timer = Timer(_delay, () {
        _timer = null;
        _hasElapsed = true;
        onElapsed?.call();
      });
    }
    return _hasElapsed;
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _hasElapsed = false;
  }
}
