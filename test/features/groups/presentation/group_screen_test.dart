import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/presentation/group_messages.dart';

import '../../../support/fake_auth_repository.dart';
import '../../../support/fake_group_repository.dart';
import '../../../support/pump_app.dart';
import 'support.dart';

typedef _Change = ({
  String name,
  String call,
  bool isMember,

  /// 보내기 직전까지의 동작.
  Future<void> Function(WidgetTester tester) prepare,
  String submit,
  String? input,
});

void main() {
  const home = FakeGroupRepository.home;
  final cabin = FakeGroupRepository.cabin;

  Future<FakeGroupRepository> open(
    WidgetTester tester, {
    bool isMember = false,
  }) async {
    final groups = FakeGroupRepository(server: [home, cabin]);
    await tester.openGroups(
      groups,
      location: AppRoutes.group(isMember ? 'g2' : 'g1'),
    );
    return groups;
  }

  Future<void> openMenu(WidgetTester tester, String action) async {
    await tester.tapAndSettle('group.member.menu.b');
    await tester.tapAndSettle(action);
  }

  testWidgets('소유자는 관리할 수 있고 나갈 수 없다', (tester) async {
    await open(tester);
    expect(find.text('구성원 2명'), findsOneWidget);
    expect(find.text('소유자 · 나'), findsOneWidget);
    expect(key('group.rename'), findsOneWidget);
    expect(key('group.invite.show'), findsOneWidget);
    expect(key('group.member.menu.b'), findsOneWidget);
    expect(key('group.member.menu.a'), findsNothing);
    expect(key('group.leave'), findsNothing);
    expect(find.text('나가려면 먼저 소유권을 넘겨 주세요'), findsOneWidget);
  });

  testWidgets('구성원은 나가기만 할 수 있다', (tester) async {
    await open(tester, isMember: true);
    expect(key('group.leave'), findsOneWidget);
    for (final name in [
      'group.rename',
      'group.delete',
      'group.invite.show',
      'group.member.menu.b',
    ]) {
      expect(key(name), findsNothing);
    }
  });

  testWidgets('이름을 바꾼다', (tester) async {
    await open(tester);
    await tester.tapAndSettle('group.rename');
    expect(find.widgetWithText(TextField, '우리집'), findsOneWidget);
    await tester.enterText(key('groupName.field'), '새집');
    await tester.tapAndSettle('groupName.submit');
    expect(key('groupName.field'), findsNothing);
    expect(find.widgetWithText(AppBar, '새집'), findsOneWidget);
  });

  testWidgets('구성원을 내보내면 초대 코드도 화면에서 지운다', (tester) async {
    final groups = await open(tester);
    await tester.tapAndSettle('group.invite.show');
    expect(key('group.invite.code'), findsOneWidget);
    await openMenu(tester, 'group.member.remove');
    expect(groups.calls, ['invite'], reason: '확인 전에는 보내지 않는다');
    await tester.tapAndSettle('confirm.submit');
    expect(groups.calls.last, 'remove b');
    expect(key('group.member.b'), findsNothing);
    expect(key('group.invite.code'), findsNothing);
  });

  testWidgets('소유권을 넘기면 구성원 화면이 된다', (tester) async {
    await open(tester);
    await openMenu(tester, 'group.member.makeOwner');
    await tester.tapAndSettle('confirm.submit');
    expect(key('group.leave'), findsOneWidget);
    expect(key('group.invite.show'), findsNothing);
  });

  for (final isMember in [true, false]) {
    testWidgets('${isMember ? '나가면' : '삭제하면'} 목록으로 간다', (tester) async {
      await open(tester, isMember: isMember);
      await tester.tapAndSettle(isMember ? 'group.leave' : 'group.delete');
      await tester.tapAndSettle('confirm.submit');
      expect(key('groups.screen'), findsOneWidget);
      expect(key('group.screen'), findsNothing);
      expect(key('groups.item.${isMember ? 'g2' : 'g1'}'), findsNothing);
      expect(key('groups.item.${isMember ? 'g1' : 'g2'}'), findsOneWidget);
    });
  }

  testWidgets('초대 코드를 보고, 복사하고, 다시 만들고, 취소한다', (tester) async {
    final copied = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') copied.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await open(tester);
    await tester.tapAndSettle('group.invite.show');
    expect(find.text('ABCD-EFGH'), findsOneWidget);
    expect(find.text('12월 29일까지 · 10명 더 참여할 수 있어요'), findsOneWidget);
    expect(find.bySemanticsLabel('초대 코드 A B C D E F G H'), findsOneWidget);

    await tester.tapAndSettle('group.invite.copy');
    expect(copied, [
      {'text': 'ABCD-EFGH'},
    ]);
    expect(find.text('복사했어요'), findsOneWidget);

    await tester.tapAndSettle('group.invite.renew');
    await tester.tapAndSettle('confirm.submit');
    expect(find.text('2222-3333'), findsOneWidget);
    expect(find.text('복사했어요'), findsNothing);

    await tester.tapAndSettle('group.invite.revoke');
    await tester.tapAndSettle('confirm.submit');
    expect(key('group.invite.code'), findsNothing);
    expect(key('group.invite.show'), findsOneWidget);
  });

  testWidgets('소유자는 집의 빈 창문을 눌러 초대 코드를 본다', (tester) async {
    await open(tester);
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(find.bySemanticsLabel('빈 창문, 구성원 초대'), findsOneWidget);
    semantics.dispose();
    await tester.tapAndSettle('group.house.invite');
    expect(key('group.invite.code'), findsOneWidget);
    // 간판 글꼴은 0 과 8 을 헷갈리기 쉽다.
    final code = tester.widget<Text>(key('group.invite.code'));
    expect(code.style?.fontFamily, isNot('BlackHanSans'));
  });

  testWidgets('보는 중에 그룹이 사라지면 제자리에서 알린다', (tester) async {
    final groups = await open(tester);
    groups
      ..server = []
      ..deliver();
    await settle(tester);
    expect(key('group.gone'), findsOneWidget);
    expect(key('group.rename'), findsNothing);
    await tester.tap(find.text('그룹 목록으로'));
    await settle(tester);
    expect(key('groups.empty'), findsOneWidget);
  });

  testWidgets('권한이 바뀌면 도착하는 대로 화면을 맞춘다', (tester) async {
    final groups = await open(tester);
    groups
      ..server = [cabin.copyWith(id: 'g1')]
      ..deliver();
    await settle(tester);
    expect(key('group.leave'), findsOneWidget);
    expect(key('group.invite.show'), findsNothing);
  });

  for (final (name, prepare) in <(String, Future<void> Function(WidgetTester))>[
    ('삭제', (tester) => tester.tapAndSettle('group.delete')),
    ('내보내기', (tester) => openMenu(tester, 'group.member.remove')),
    ('넘기기', (tester) => openMenu(tester, 'group.member.makeOwner')),
    for (final action in ['renew', 'revoke'])
      (
        action,
        (tester) async {
          await tester.tapAndSettle('group.invite.show');
          await tester.tapAndSettle('group.invite.$action');
        },
      ),
  ]) {
    testWidgets('확인 창을 연 채 세션이 끊겨도 창을 닫을 수 있다: $name', (tester) async {
      final auth = FakeAuthRepository(
        status: FakeAuthRepository.signedIn,
        serverName: '엄마',
      );
      final groups = FakeGroupRepository(server: [home]);
      await tester.openGroups(
        groups,
        location: AppRoutes.group('g1'),
        auth: auth,
      );
      await prepare(tester);
      groups.failure = GroupFailure.signedOut;
      auth.expireSession();
      await settle(tester);

      await tester.tapAndSettle('confirm.submit');
      expect(key('confirm.error'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await settle(tester);

      expect(find.byType(AlertDialog), findsNothing);
      expect(key('auth.email'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  final changes = <_Change>[
    (
      name: '이름 변경',
      call: 'rename 새집',
      isMember: false,
      prepare: (tester) async {
        await tester.tapAndSettle('group.rename');
        await tester.enterText(key('groupName.field'), '새집');
      },
      submit: 'groupName.submit',
      input: '새집',
    ),
    (
      name: '코드 보기',
      call: 'invite',
      isMember: false,
      prepare: (_) async {},
      submit: 'group.invite.show',
      input: null,
    ),
    for (final (name, call) in [('재발급', 'renew'), ('코드 취소', 'revoke')])
      (
        name: name,
        call: call,
        isMember: false,
        prepare: (tester) async {
          await tester.tapAndSettle('group.invite.show');
          await tester.tapAndSettle('group.invite.$call');
        },
        submit: 'confirm.submit',
        input: null,
      ),
    (
      name: '내보내기',
      call: 'remove b',
      isMember: false,
      prepare: (tester) => openMenu(tester, 'group.member.remove'),
      submit: 'confirm.submit',
      input: null,
    ),
    (
      name: '넘기기',
      call: 'transfer b',
      isMember: false,
      prepare: (tester) => openMenu(tester, 'group.member.makeOwner'),
      submit: 'confirm.submit',
      input: null,
    ),
    (
      name: '나가기',
      call: 'leave',
      isMember: true,
      prepare: (tester) => tester.tapAndSettle('group.leave'),
      submit: 'confirm.submit',
      input: null,
    ),
    (
      name: '삭제',
      call: 'delete',
      isMember: false,
      prepare: (tester) => tester.tapAndSettle('group.delete'),
      submit: 'confirm.submit',
      input: null,
    ),
    (
      name: '만들기',
      call: 'create 새집',
      isMember: false,
      prepare: (tester) async {
        await openRoute(tester, AppRoutes.groups);
        await tester.tapAndSettle('groups.create');
        await tester.enterText(key('groupName.field'), '새집');
      },
      submit: 'groupName.submit',
      input: '새집',
    ),
    (
      name: '참여',
      call: 'join ABCDEFGH',
      isMember: false,
      prepare: (tester) async {
        await openRoute(tester, AppRoutes.groups);
        await tester.tapAndSettle('groups.join');
        await tester.enterText(key('join.code'), 'abcd-efgh');
      },
      submit: 'join.submit',
      input: 'abcd-efgh',
    ),
  ];

  for (final change in changes) {
    for (final failure in [GroupFailure.offline, GroupFailure.notAllowed]) {
      testWidgets('${change.name} 실패를 한 번 알린다: ${failure.name}', (
        tester,
      ) async {
        final groups = await open(tester, isMember: change.isMember);
        await change.prepare(tester);
        groups.failure = failure;
        await tester.tapAndSettle(change.submit);

        expect(groups.calls.last, change.call);
        expect(find.text(failure.message), findsOneWidget);
        if (change.input case final input?) {
          expect(find.widgetWithText(TextField, input), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('${change.name}: 두 번 눌러도 1번만 보낸다', (tester) async {
      final groups = await open(tester, isMember: change.isMember);
      await change.prepare(tester);
      groups
        ..calls.clear()
        ..gate = Completer<void>();
      await tester.tap(key(change.submit));
      await tester.tap(key(change.submit), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(key(change.submit), warnIfMissed: false);
      if (change.input != null) {
        await tester.testTextInput.receiveAction(TextInputAction.done);
      }
      groups.gate!.complete();
      await settle(tester);
      expect(groups.calls, [change.call]);
    });
  }

  testWidgets('접근성과 큰 글자: 상세', (tester) async {
    tester.useSmallScreenWithLargeText();
    await open(tester);
    await tester.tapAndSettle('group.invite.show');
    await tester.expectAccessible();
    await tester.scrollUntilVisible(
      key('group.delete'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.expectAccessible();
    expect(tester.takeException(), isNull);
  });
}
