import 'package:nest/core/backend/backend_config.dart';
import 'package:nest/core/backend/secure_session_storage.dart';
import 'package:nest/core/no_retry.dart';
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'backend_client.g.dart';

@Riverpod(keepAlive: true)
BackendConfig? backendConfig(Ref ref) => BackendConfig.fromEnvironment();

/// 서버 설정이 없으면 null. 장보기는 이 값을 기다리지 않는다.
@Riverpod(keepAlive: true, retry: noRetry)
Future<SupabaseClient?> backendClient(Ref ref) async {
  final config = ref.watch(backendConfigProvider);
  if (config == null) return null;
  final storage = SecureSessionStorage(
    directory: await getApplicationSupportDirectory(),
  );
  try {
    final supabase = await Supabase.initialize(
      url: config.url.toString(),
      publishableKey: config.publishableKey,
      // 라이브러리 로그에 이메일이 섞일 수 있어 끈다.
      debug: false,
      authOptions: FlutterAuthClientOptions(
        authFlowType: AuthFlowType.implicit,
        localStorage: storage,
        // 링크 로그인을 쓰지 않으므로 외부 링크로 세션이 바뀌지 않게 한다.
        detectSessionInUri: false,
      ),
    );
    return supabase.client;
  } on Object {
    // 반쯤 켜진 상태로 남으면 다시 시도해도 초기화를 건너뛴다.
    if (Supabase.instance.isInitialized) await Supabase.instance.dispose();
    rethrow;
  }
}
