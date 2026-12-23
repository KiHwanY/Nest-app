enum LocalColumnType { text, integer, real }

/// 동기화 엔진에 넘길 테이블 정의. feature 가 엔진 타입을 몰라도 되게 한다.
final class LocalTableSpec {
  const new({
    required this.name,
    required this.columns,
    required this.localOnly,
    this.uploadFunction,
    this.trackedPrevious = const [],
  });

  final String name;

  /// `id` 는 엔진이 자동으로 추가하므로 넣지 않는다.
  final Map<String, LocalColumnType> columns;

  /// true 이면 이 기기에만 저장하고 업로드 큐에 쌓지 않는다.
  ///
  /// 주의: 출시한 테이블의 값을 true 에서 false 로 바꾸거나 테이블 정의를
  /// 제거하면 엔진이 기존 데이터를 영구 삭제한다. 새 테이블로 복사해야 한다.
  final bool localOnly;

  /// 이 기기의 변경을 받을 서버 함수. 동기화 테이블인데 null 이면 앱은 읽기만
  /// 한다.
  final String? uploadFunction;

  /// 변경 전 값을 함께 보낼 컬럼. 서버가 충돌을 판정할 때 쓴다.
  final List<String> trackedPrevious;
}
