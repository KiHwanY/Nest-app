import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/domain/group_name.dart';
import 'package:nest/features/groups/domain/group_repository.dart';

import 'support/device.dart';

/// 앱의 그룹 저장소를 실제 서버와 동기화 서비스에 붙인다. 변경은 요청의 응답이
/// 아니라 동기화로 도착한 것만 확인한다.
void main() {
  test('생성, 초대, 응답을 잃은 참여, 이름 변경, 넘기기, 나가기, 삭제', () async {
    final a = await Device.open();
    final b = await Device.open();
    await a.signIn('엄마');
    await b.signIn('아빠');
    final mom = _groupsOf(a);
    final dad = _groupsOf(b);
    Matcher failsWith(GroupFailure failure) => throwsA(
      isA<GroupFailureException>().having((e) => e.failure, 'failure', failure),
    );
    Future<void> arrives(
      GroupRepository groups,
      bool Function(List<Group> groups) settled,
    ) async => expect(await groups.waitUntil(settled), isTrue);

    final ids = mom.newGroupIds();
    await mom.create(GroupName.tryParse('우리집')!, ids);
    final id = ids.groupId;
    await arrives(mom, (groups) => groups.singleOrNull?.id == id);
    expect(await mom.watchSync(a.user.id).first, GroupSync.ready);
    final invite = await mom.getOrCreateInvite(id);
    expect(invite.remainingUses, 10);

    // 시도를 기록하는 요청은 받고, 참여한 응답만 잃는다.
    b.http.loseReplyOf = 'accept_invite';
    await expectLater(dad.join(invite.code), failsWith(GroupFailure.offline));
    expect(b.http.loseReplyOf, isNull);
    expect(await dad.join(invite.code), id);
    expect((await mom.getOrCreateInvite(id)).remainingUses, 9);

    await mom.rename(id, GroupName.tryParse('새집')!);
    await arrives(dad, (groups) => groups.singleOrNull?.name == '새집');
    final joined = (await dad.watchGroups(b.user.id).first).single;
    expect(joined.myRole, GroupRole.member);
    expect(joined.members.map((m) => (m.displayName, m.role)), [
      ('엄마', GroupRole.owner),
      ('아빠', GroupRole.member),
    ]);

    await expectLater(mom.leave(id), failsWith(GroupFailure.ownerMustTransfer));
    await mom.transferOwnership(id, b.user.id);
    await arrives(
      dad,
      (groups) => groups.singleOrNull?.myRole == GroupRole.owner,
    );
    await mom.leave(id);
    await arrives(mom, (groups) => groups.isEmpty);
    expect(await a.count('group_members'), 0);
    await arrives(dad, (groups) => groups.singleOrNull?.members.length == 1);

    await dad.delete(id);
    // 응답을 잃었다고 보고 다시 보내도 성공이다.
    await dad.delete(id);
    await arrives(dad, (groups) => groups.isEmpty);
  });
}

SupabaseGroupRepository _groupsOf(Device device) {
  final groups = SupabaseGroupRepository(
    device.client,
    device.database,
    UuidV7IdGenerator(),
  );
  addTearDown(groups.dispose);
  return groups;
}
