/// 동기화 계층이 서버와 만나는 지점. 엔진은 어떤 서버인지, 서버 구현은 어떤
/// 엔진인지 모른다.
abstract interface class SyncBackend {
  /// 동기화 서비스의 주소.
  Uri get endpoint;

  /// 지금 로그인한 계정.
  String get userId;

  /// [refresh] 가 true 이면 서버가 이전 토큰을 거부한 것이다.
  Future<String> accessToken({required bool refresh});

  /// 결과는 [mutations] 와 같은 순서와 개수다. 최대 [maxMutations] 건.
  /// 요청 전체가 실패하면 [UploadException] 을 던진다.
  Future<List<MutationResult>> upload(
    String function,
    List<SyncMutation> mutations,
  );
}

const maxMutations = 100;

enum MutationKind { put, patch }

final class SyncMutation {
  const new({
    required this.id,
    required this.kind,
    required this.data,
    this.previous = const {},
  });

  final String id;
  final MutationKind kind;

  /// patch 이면 바뀐 컬럼만 들어 있다.
  final Map<String, Object?> data;
  final Map<String, Object?> previous;
}

/// [ignored] 는 충돌 규칙에 따라 서버의 값을 유지했다는 뜻이다.
enum MutationStatus { applied, ignored, rejected }

final class MutationResult {
  const new(this.status, {this.reason});

  final MutationStatus status;

  /// 거부한 이유.
  final String? reason;
}

enum UploadFailure {
  /// 서버에 닿지 못했거나 일시적인 문제다. 그대로 다시 보낸다.
  retry,

  /// 토큰을 새로 받아 다시 보낸다.
  unauthorized,

  /// 서버에서 계정이 지워졌다.
  accountGone,

  /// 값 때문에 요청 전체가 거부됐다. 나눠 보내 어느 것인지 찾는다.
  badData,

  /// 서버 배포나 설정 문제다. 버리지 않고 두었다가 다시 보낸다.
  serverProblem,
}

final class UploadException implements Exception {
  const new(this.failure);

  final UploadFailure failure;
}
