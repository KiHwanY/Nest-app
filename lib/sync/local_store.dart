import 'package:drift/drift.dart';
import 'package:nest/sync/sync_engine.dart';

/// 로컬 SQLite 파일 하나. 엔진 타입을 바깥에 드러내지 않는다.
abstract interface class LocalStore {
  QueryExecutor get executor;

  SyncEngine get sync;

  Future<void> close();
}
