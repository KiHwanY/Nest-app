import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sync_providers.g.dart';

@Riverpod(keepAlive: true, retry: noRetry)
Future<SyncEngine> syncEngine(Ref ref) async =>
    (await ref.watch(appDatabaseProvider.future)).sync;

@Riverpod(retry: noRetry)
Stream<SyncState> syncState(Ref ref) async* {
  yield* (await ref.watch(syncEngineProvider.future)).watchState();
}

@Riverpod(retry: noRetry)
Stream<List<SyncRejection>> syncRejections(Ref ref) async* {
  yield* (await ref.watch(syncEngineProvider.future)).watchRejections();
}
