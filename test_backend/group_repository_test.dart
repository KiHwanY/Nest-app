import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/auth/domain/email_address.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../test/support/test_database.dart';
import 'support/backend.dart';

/// 앱의 그룹 저장소를 실제 서버에 붙여 요청 이름과 응답 형식을 확인한다.
void main() {
  test('생성, 초대, 응답을 잃은 참여, 이름 변경, 넘기기, 나가기, 삭제', () async {
    final mom = await _Device.signIn('엄마');
    final dad = await _Device.signIn('아빠');
    Matcher failsWith(GroupFailure failure) => throwsA(
      isA<GroupFailureException>().having((e) => e.failure, 'failure', failure),
    );

    final ids = mom.groups.newGroupIds();
    await mom.groups.create(GroupName.tryParse('우리집')!, ids);
    final id = ids.groupId;
    final invite = await mom.groups.getOrCreateInvite(id);
    expect(invite.remainingUses, 10);

    dad.http.dropReplyOf = 'accept_invite';
    await expectLater(
      dad.groups.join(invite.code),
      failsWith(GroupFailure.offline),
    );
    expect(dad.http.dropped, 1);
    dad.http.dropReplyOf = null;
    expect(await dad.groups.join(invite.code), id);
    expect((await mom.groups.getOrCreateInvite(id)).remainingUses, 9);

    await mom.groups.rename(id, GroupName.tryParse('새집')!);
    final joined = await dad.refreshed();
    expect(joined.single.name, '새집');
    expect(joined.single.myRole, GroupRole.member);
    expect(joined.single.members.map((m) => (m.displayName, m.role)), [
      ('엄마', GroupRole.owner),
      ('아빠', GroupRole.member),
    ]);

    await expectLater(
      mom.groups.leave(id),
      failsWith(GroupFailure.ownerMustTransfer),
    );
    await mom.groups.transferOwnership(id, dad.userId);
    await mom.groups.leave(id);
    expect(await mom.refreshed(), isEmpty);
    expect(
      await mom.database.select(mom.database.cachedGroupMembers).get(),
      isEmpty,
    );
    expect((await dad.refreshed()).single.members, hasLength(1));

    await dad.groups.delete(id);
    // 응답을 잃었다고 보고 다시 보내도 성공이다.
    await dad.groups.delete(id);
    expect(await dad.refreshed(), isEmpty);
  });
}

final class _Device {
  new(this.userId, this.database, this.groups, this.http);

  final String userId;
  final AppDatabase database;
  final SupabaseGroupRepository groups;
  final _LossyClient http;

  static Future<_Device> signIn(String name) async {
    final database = await openTestDatabase(createTemporaryDatabasePath());
    final httpClient = _LossyClient();
    final client = SupabaseClient(
      const String.fromEnvironment('SUPABASE_URL'),
      const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
      httpClient: httpClient,
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    final auth = SupabaseAuthRepository(client, database);
    final groups = SupabaseGroupRepository(
      client,
      database,
      UuidV7IdGenerator(),
    );
    addTearDown(() async {
      await groups.dispose();
      await auth.dispose();
      await client.dispose();
      await database.close();
    });
    final email = EmailAddress.tryParse(newEmail())!;
    await auth.sendCode(email);
    await auth.verifyCode(email, (await readMail(email.value)).code);
    final status = await auth.watchStatus().firstWhere((s) => s is SignedIn);
    await auth.saveDisplayName(DisplayName.tryParse(name)!);
    return _Device((status as SignedIn).userId, database, groups, httpClient);
  }

  Future<List<Group>> refreshed() async {
    await groups.refresh();
    return await groups.watchGroups(userId).first;
  }
}

/// 서버에는 전달하고 응답만 버린다.
final class _LossyClient extends http.BaseClient {
  final _inner = http.Client();
  String? dropReplyOf;
  int dropped = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    if (request.url.pathSegments.last != dropReplyOf) return response;
    await response.stream.drain<void>();
    dropped++;
    throw const SocketException('응답을 받지 못함');
  }
}
