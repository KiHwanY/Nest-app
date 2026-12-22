/// Riverpod 의 자동 재시도를 끈다. 로컬 DB 오류는 바로 화면에 알리고
/// 사용자가 "다시 시도"를 누르게 한다.
Duration? noRetry(int retryCount, Object error) => null;
