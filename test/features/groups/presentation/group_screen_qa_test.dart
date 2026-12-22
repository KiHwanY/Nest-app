import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/presentation/group_messages.dart';

import '../../../support/fake_auth_repository.dart';
import '../../../support/fake_group_repository.dart';
import '../../../support/pump_app.dart';
import 'support.dart';

void main() {
  Future<FakeGroupRepository> open(
    WidgetTester tester, {
    String? location,
    FakeAuthRepository? auth,
  }) async {
    final groups = FakeGroupRepository(server: [FakeGroupRepository.home]);
    await tester.openGroups(
      groups,
      location: location ?? AppRoutes.group('g1'),
      auth: auth,
    );
    return groups;
  }

  testWidgets('처리 중인 확인 창은 바깥 누르기나 뒤로 가기로 닫히지 않는다', (tester) async {
    final groups = await open(tester);
    await tester.tapAndSettle('group.delete');
    groups.gate = Completer<void>();
    await tester.tapAndSettle('confirm.submit');

    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);

    groups.gate!.complete();
    await settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(key('groups.screen'), findsOneWidget);
    expect(groups.calls, ['delete']);
  });

  Future<void> member(WidgetTester tester, String action) async {
    await tester.tapAndSettle('group.member.menu.b');
    await tester.tapAndSettle(action);
    await tester.tapAndSettle('confirm.submit');
  }

  for (final (name, change) in <(String, Future<void> Function(WidgetTester))>[
    (
      '이름 변경',
      (tester) async {
        await tester.tapAndSettle('group.rename');
        await tester.enterText(key('groupName.field'), '새집');
        await tester.tapAndSettle('groupName.submit');
      },
    ),
    ('내보내기', (tester) => member(tester, 'group.member.remove')),
    ('넘기기', (tester) => member(tester, 'group.member.makeOwner')),
    (
      '삭제',
      (tester) async {
        await tester.tapAndSettle('group.delete');
        await tester.tapAndSettle('confirm.submit');
      },
    ),
  ]) {
    testWidgets('$name 은 성공하고 갱신만 실패하면 오류 없이 알린다', (tester) async {
      final groups = await open(tester);
      groups.refreshFailure = GroupFailure.offline;
      await change(tester);
      expect(key('groups.notice'), findsOneWidget);
      expect(key('groups.stale'), findsNothing);
      expect(find.text(GroupFailure.offline.message), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(key('groupName.field'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final location in [AppRoutes.groups, AppRoutes.group('g1')]) {
    testWidgets('서버 설정이 없으면 $location 에서 알리고 요청하지 않는다', (tester) async {
      final groups = await open(
        tester,
        location: location,
        auth: FakeAuthRepository(status: const AuthStatus.unavailable()),
      );
      expect(find.text('이 빌드에는 서버 설정이 없어요'), findsOneWidget);
      expect(groups.refreshes, 0);
    });
  }
}
