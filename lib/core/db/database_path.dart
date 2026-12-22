import 'package:nest/core/no_retry.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'database_path.g.dart';

@Riverpod(keepAlive: true, retry: noRetry)
Future<String> databasePath(Ref ref) async {
  final directory = await getApplicationSupportDirectory();
  await directory.create(recursive: true);
  return p.join(directory.path, 'nest.db');
}
