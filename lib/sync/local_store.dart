import 'package:drift/drift.dart';

/// 로컬 SQLite 파일 하나. 엔진 타입을 바깥에 드러내지 않는다.
abstract interface class LocalStore {
  QueryExecutor get executor;

  Future<void> close();
}
