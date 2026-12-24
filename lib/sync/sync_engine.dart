import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:nest/sync/sync_backend.dart';

part 'sync_engine.freezed.dart';

enum SyncPhase {
  /// 연결을 요청하지 않았다.
  off,
  connecting,
  online,

  /// 서버에 닿지 못한다. 자동으로 다시 시도한다.
  offline,

  /// 서버가 거부하거나 설정이 잘못됐다.
  failed,
}

@freezed
abstract class SyncState with _$SyncState {
  const factory({
    required SyncPhase phase,

    /// 한 번이라도 끝까지 받았는지. false 이면 "없음" 이라고 단정할 수 없다.
    required bool hasSynced,
    required DateTime? lastSyncedAt,

    /// 아직 보내지 못한 항목 수. 같은 항목을 여러 번 고쳐도 1이다.
    required int pendingRecords,
    required bool isUploading,

    /// 기기에 있는 동기화 데이터의 주인. 데이터가 없으면 null.
    required String? ownerId,

    /// 세션이 끊겨, 보내지 못한 변경을 숨긴 채 보관하고 있는지.
    required bool isSuspended,
  }) = _SyncState;
}

/// 서버가 받아 주지 않은 항목. 사용자가 확인할 때까지 남긴다.
@freezed
abstract class SyncRejection with _$SyncRejection {
  const factory({
    required String table,
    required String recordId,
    required MutationKind kind,
    required String reason,

    /// 거부될 때 이 기기에 있던 행.
    required Map<String, Object?> data,
  }) = _SyncRejection;
}

/// 세션을 끝낼 때 보내지 못한 변경을 어떻게 할지.
enum UnsentPolicy {
  discard,

  /// 숨긴 채 보관한다. 같은 계정이 돌아오면 이어서 보낸다.
  hide,

  /// 세션을 끝내지 않고 그대로 둔다.
  abort,
}

abstract interface class SyncEngine {
  /// 구독하면 현재 상태부터 알린다.
  Stream<SyncState> watchState();

  /// 데이터의 주인이 다르면 먼저 비운다. 같은 계정으로 다시 불러도 안전하다.
  Future<void> connect(SyncBackend backend);

  /// 데이터와 보내지 못한 변경은 남긴다.
  Future<void> disconnect();

  /// 연결을 지금 다시 시도한다. 연결한 계정이 없으면 아무것도 하지 않는다.
  Future<void> restart();

  Future<int> pendingRecords();

  /// [timeout] 안에 모두 보냈으면 true.
  Future<bool> flush(Duration timeout);

  /// 계정의 데이터를 비웠으면 true. 보내지 못한 변경이 있으면 [unsent] 를 따르고,
  /// 비우지 않았으면 false 다. 거부된 항목의 기록은 같은 계정이 돌아와 볼 수 있게
  /// 남긴다. 계정이 사라졌으면 [forgetRejections] 로 함께 지운다.
  Future<bool> endSession({
    required UnsentPolicy unsent,
    bool forgetRejections = false,
  });

  /// 데이터 주인의 거부된 항목.
  Stream<List<SyncRejection>> watchRejections();

  /// 사용자가 확인한 항목의 기록을 지운다.
  Future<void> dismissRejections(Set<String> recordIds);
}
