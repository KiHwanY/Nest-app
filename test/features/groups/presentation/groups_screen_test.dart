import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/presentation/group_messages.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';

import '../../../support/fake_auth_repository.dart';
import '../../../support/fake_group_repository.dart';
import '../../../support/fake_shopping_repository.dart';
import '../../../support/pump_app.dart';
import 'support.dart';

void main() {
  const home = FakeGroupRepository.home;
  final cabin = FakeGroupRepository.cabin;

  group('목록의 상태', () {
    testWidgets('처음 받는 동안에는 "그룹 없음" 으로 보이지 않는다', (tester) async {
      final groups = FakeGroupRepository()..refreshGate = Completer<void>();
      await tester.openGroups(groups);
      expect(find.bySemanticsLabel('그룹 정보를 받는 중'), findsOneWidget);
      expect(key('groups.empty'), findsNothing);

      groups.refreshGate!.complete();
      await settle(tester);
      expect(key('groups.empty'), findsOneWidget);
      expect(key('groups.notShared'), findsOneWidget);
      expect(key('groups.create'), findsOneWidget);
      expect(key('groups.join'), findsOneWidget);
    });

    testWidgets('한 번도 받지 못했으면 다시 시도할 수 있다', (tester) async {
      final groups = FakeGroupRepository(server: [home])
        ..refreshFailure = GroupFailure.offline;
      await tester.openGroups(groups);
      expect(find.text('그룹 정보를 아직 받지 못했어요'), findsOneWidget);
      expect(key('groups.empty'), findsNothing);
      expect(key('groups.stale'), findsNothing);

      groups.refreshFailure = null;
      await tester.tapAndSettle('groups.retry');
      expect(key('groups.item.g1'), findsOneWidget);
    });

    for (final (failure, text) in [
      (GroupFailure.offline, '오프라인이에요. 마지막으로 받은 정보예요.'),
      (GroupFailure.unknown, '새로 받지 못했어요. 마지막으로 받은 정보예요.'),
    ]) {
      testWidgets('캐시가 있으면 보여 주고 알린다: ${failure.name}', (tester) async {
        final groups = FakeGroupRepository(cached: [home, cabin])
          ..refreshFailure = failure;
        await tester.openGroups(groups);
        expect(find.text(text), findsOneWidget);
        expect(key('groups.stale'), findsOneWidget);
        expect(key('groups.item.g1'), findsOneWidget);
        expect(key('groups.item.g2'), findsOneWidget);
        expect(key('groups.notShared'), findsOneWidget);
        expect(key('groups.create'), findsOneWidget);
      });
    }

    testWidgets('로그인하지 않았으면 로그인 화면을 보인다', (tester) async {
      final groups = FakeGroupRepository();
      await tester.openGroups(groups, auth: FakeAuthRepository());
      expect(key('auth.gate'), findsOneWidget);
      expect(key('auth.email'), findsOneWidget);
      expect(groups.refreshes, 0);
    });

    testWidgets('이름이 없으면 이름부터 묻는다', (tester) async {
      await tester.openGroups(
        FakeGroupRepository(),
        auth: FakeAuthRepository(status: FakeAuthRepository.signedIn),
      );
      expect(key('auth.displayName'), findsOneWidget);
      expect(key('groups.screen'), findsNothing);
    });
  });

  testWidgets('장보기에서 그룹과 계정으로 간다', (tester) async {
    await tester.openGroups(FakeGroupRepository(), location: AppRoutes.home);
    await tester.tapAndSettle('shopping.openGroups');
    expect(key('groups.screen'), findsOneWidget);
    await tester.tapAndSettle('groups.openAccount');
    expect(key('account.screen'), findsOneWidget);
    expect(key('group.screen'), findsNothing);
  });

  testWidgets('당기거나 앱으로 돌아오면 새로 받는다', (tester) async {
    final groups = FakeGroupRepository(server: [home]);
    await tester.openGroups(groups);
    expect(groups.refreshes, 1);

    await tester.fling(key('groups.item.g1'), const Offset(0, 400), 1000);
    await settle(tester);
    expect(groups.refreshes, 2);

    // 상세가 위에 있으면 상세만 새로 받는다.
    await tester.tapAndSettle('groups.item.g1');
    expect(groups.refreshes, 3);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(groups.refreshes, 4);
  });

  testWidgets('시트를 연 채 세션이 끊겨도 닫고 다시 로그인할 수 있다', (tester) async {
    final auth = FakeAuthRepository(
      status: FakeAuthRepository.signedIn,
      serverName: '엄마',
    );
    final groups = FakeGroupRepository()..failure = GroupFailure.signedOut;
    await tester.openGroups(groups, auth: auth);
    await tester.tapAndSettle('groups.join');
    auth.expireSession();
    await settle(tester);
    await tester.enterText(key('join.code'), 'ABCDEFGH');
    await tester.tapAndSettle('join.submit');
    expect(find.text('로그인이 풀렸어요. 다시 로그인해 주세요'), findsOneWidget);
    await tester.tapAt(const Offset(200, 20));
    await settle(tester);
    expect(key('join.code'), findsNothing);
    expect(key('auth.email'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('만들기', () {
    testWidgets('만들면 상세로 간다', (tester) async {
      final groups = FakeGroupRepository();
      await tester.openGroups(groups);
      await tester.tapAndSettle('groups.create');
      await tester.enterText(key('groupName.field'), ' 우리집 ');
      await tester.tapAndSettle('groupName.submit');
      expect(groups.calls, ['create 우리집']);
      expect(key('group.screen'), findsOneWidget);
      expect(key('groupName.field'), findsNothing);
    });

    testWidgets('빈 이름은 보내지 않는다', (tester) async {
      final groups = FakeGroupRepository();
      await tester.openGroups(groups);
      await tester.tapAndSettle('groups.create');
      await tester.tapAndSettle('groupName.submit');
      expect(find.text('그룹 이름을 1~30자로 입력해 주세요'), findsOneWidget);
      expect(groups.calls, isEmpty);
    });

    testWidgets('실패한 뒤 이름을 고쳐도 같은 id 로 보낸다', (tester) async {
      final groups = FakeGroupRepository()..failure = GroupFailure.offline;
      await tester.openGroups(groups);
      await tester.tapAndSettle('groups.create');
      await tester.enterText(key('groupName.field'), '우리집');
      await tester.tapAndSettle('groupName.submit');
      groups.failure = null;
      await tester.enterText(key('groupName.field'), '새집');
      await tester.tapAndSettle('groupName.submit');
      expect(groups.calls, ['create 우리집', 'create 새집']);
      expect(groups.createdIds.toSet(), hasLength(1));
    });

    testWidgets('만들었지만 새로 받지 못하면 목록에서 알린다', (tester) async {
      final groups = FakeGroupRepository(server: [home]);
      await tester.openGroups(groups);
      await tester.tapAndSettle('groups.create');
      groups.refreshFailure = GroupFailure.offline;
      await tester.enterText(key('groupName.field'), '새집');
      await tester.tapAndSettle('groupName.submit');
      expect(key('groupName.field'), findsNothing);
      expect(key('group.screen'), findsNothing);
      expect(key('groups.notice'), findsOneWidget);
      expect(find.text(GroupFailure.offline.message), findsNothing);
      expect(key('groups.stale'), findsNothing);

      groups.refreshFailure = null;
      await tester.fling(key('groups.item.g1'), const Offset(0, 400), 1000);
      await settle(tester);
      expect(key('groups.notice'), findsNothing);
      expect(key('groups.item.new-0'), findsOneWidget);
    });

    testWidgets('나중에 시작한 갱신이 먼저 끝났으면 알리지 않는다', (tester) async {
      final groups = FakeGroupRepository(server: [home]);
      await tester.openGroups(groups);
      await tester.tapAndSettle('groups.create');
      await tester.enterText(key('groupName.field'), '새집');
      final slow = groups.refreshGate = Completer<void>();
      await tester.tapAndSettle('groupName.submit');
      await tester.tapAt(const Offset(200, 20));
      await settle(tester);

      groups.refreshGate = null;
      await tester.fling(key('groups.item.g1'), const Offset(0, 400), 1000);
      await settle(tester);
      expect(key('groups.item.new-0'), findsOneWidget);
      slow.completeError(const GroupFailureException(GroupFailure.offline));
      await settle(tester);

      expect(key('groups.notice'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('처리 중에 시트를 닫으면 이동하지 않는다', (tester) async {
      final groups = FakeGroupRepository()..gate = Completer<void>();
      await tester.openGroups(groups);
      await tester.tapAndSettle('groups.create');
      await tester.enterText(key('groupName.field'), '우리집');
      await tester.tapAndSettle('groupName.submit');
      await tester.tapAt(const Offset(200, 20));
      // 닫히는 도중에 끝나도 아래 화면을 닫지 않는다.
      await tester.pump(const Duration(milliseconds: 20));
      groups.gate!.complete();
      await settle(tester);
      expect(key('groups.screen'), findsOneWidget);
      expect(key('group.screen'), findsNothing);
      expect(key('groups.item.new-0'), findsOneWidget);
    });

    testWidgets('실패가 장보기의 실행 취소를 지우지 않는다', (tester) async {
      final shopping = FakeShoppingRepository();
      await shopping.add(ShoppingItemInput.parse(name: '우유'));
      final groups = FakeGroupRepository()..failure = GroupFailure.offline;
      await tester.openGroups(
        groups,
        location: AppRoutes.home,
        shopping: shopping,
      );
      await tester.drag(
        find.widgetWithText(ShoppingItemTile, '우유'),
        const Offset(-600, 0),
      );
      await settle(tester);
      Future<void> tapQuickly(String name) async {
        await tester.tap(key(name));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      await tapQuickly('shopping.openGroups');
      await tapQuickly('groups.create');
      await tester.enterText(key('groupName.field'), '우리집');
      await tapQuickly('groupName.submit');
      expect(find.text('인터넷에 연결한 뒤 다시 시도해 주세요'), findsOneWidget);
      expect(find.text('실행 취소'), findsOneWidget);
    });
  });

  group('참여', () {
    testWidgets('코드를 정리해 보내고 상세로 간다', (tester) async {
      final groups = FakeGroupRepository();
      await tester.openGroups(groups);
      await tester.tapAndSettle('groups.join');
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: key('groups.notShared'),
        ),
        findsOneWidget,
      );
      await tester.enterText(key('join.code'), 'abcd-efgh');
      await tester.tapAndSettle('join.submit');
      expect(groups.calls, ['join ABCDEFGH']);
      expect(key('group.screen'), findsOneWidget);
      expect(find.text('주말집'), findsOneWidget);
    });

    testWidgets('형식이 틀린 코드는 보내지 않는다', (tester) async {
      final groups = FakeGroupRepository();
      await tester.openGroups(groups);
      await tester.tapAndSettle('groups.join');
      for (final code in ['ABCDEFG', 'ABCDEFGHJ', 'ABCDEFGU']) {
        await tester.enterText(key('join.code'), code);
        await tester.tapAndSettle('join.submit');
        expect(find.text('코드 8자리를 확인해 주세요'), findsOneWidget);
      }
      expect(groups.calls, isEmpty);
    });

    for (final (failure, text) in [
      (GroupFailure.invalidInvite, '코드가 틀렸거나 만료됐어요'),
      (GroupFailure.rateLimited, '1시간에 10번까지'),
      (GroupFailure.groupFull, '그룹 인원이 가득 찼어요'),
      (GroupFailure.limitReached, '10개까지 참여'),
    ]) {
      testWidgets('이유를 알린다: ${failure.name}', (tester) async {
        final groups = FakeGroupRepository()..failure = failure;
        await tester.openGroups(groups);
        await tester.tapAndSettle('groups.join');
        await tester.enterText(key('join.code'), 'ABCDEFGH');
        await tester.tapAndSettle('join.submit');
        expect(find.textContaining(text), findsOneWidget);
        expect(find.widgetWithText(TextField, 'ABCDEFGH'), findsOneWidget);
      });
    }
  });

  for (final sheet in [null, 'groups.create', 'groups.join']) {
    testWidgets('접근성과 큰 글자: ${sheet ?? '목록'}', (tester) async {
      tester.useSmallScreenWithLargeText();
      await tester.openGroups(FakeGroupRepository(server: [home, cabin]));
      if (sheet != null) await tester.tapAndSettle(sheet);
      await tester.expectAccessible();
      expect(tester.takeException(), isNull);
    });
  }
}
