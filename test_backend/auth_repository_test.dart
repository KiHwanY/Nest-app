import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/auth/domain/email_address.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../test/support/test_database.dart';
import 'support/backend.dart';

/// 앱의 구현을 실제 서버에 붙여 오류 코드와 RPC 이름이 맞는지 확인한다.
void main() {
  test('로그인, 이름 저장, 로그아웃, 재로그인, 계정 삭제', () async {
    final database = await openTestDatabase(createTemporaryDatabasePath());
    final client = SupabaseClient(
      const String.fromEnvironment('SUPABASE_URL'),
      const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    final repository = SupabaseAuthRepository(client, database);
    addTearDown(() async {
      await repository.dispose();
      await client.dispose();
      await database.close();
    });
    Matcher failsWith(AuthFailure failure) => throwsA(
      isA<AuthFailureException>().having((e) => e.failure, 'failure', failure),
    );
    final email = EmailAddress.tryParse(newEmail())!;

    await repository.sendCode(email);
    final code = (await readMail(email.value)).code;
    await expectLater(
      repository.sendCode(email),
      failsWith(AuthFailure.rateLimited),
    );
    await expectLater(
      repository.verifyCode(email, code == '000000' ? '111111' : '000000'),
      failsWith(AuthFailure.invalidCode),
    );
    await repository.verifyCode(email, code);
    expect(
      await repository.watchStatus().firstWhere((s) => s is SignedIn),
      isA<SignedIn>().having((s) => s.email, 'email', email.value),
    );

    await repository.refreshProfile();
    expect(await repository.watchDisplayName().first, isNull);
    await repository.saveDisplayName(DisplayName.tryParse('엄마')!);
    await database.delete(database.cachedProfiles).go();
    await repository.refreshProfile();
    expect(await repository.watchDisplayName().first, '엄마');

    await repository.deleteAccount();
    await repository.watchStatus().firstWhere((s) => s is SignedOut);
    expect(await repository.watchDisplayName().first, isNull);
  });
}
