import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/core/widgets/member_avatar.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/presentation/widgets/house_scene.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/presentation/widgets/celebration_card.dart';
import 'package:nest/features/shopping/presentation/widgets/shopping_item_tile.dart';

import '../../support/fake_auth_repository.dart';
import '../../support/fake_group_repository.dart';
import '../../support/fake_list_directory.dart';
import '../../support/fake_shopping_repository.dart';
import '../../support/pump_app.dart';

/// 디자인 QA(D3~D6): 작은 화면·큰 글자·가로 화면에서 넘침, 누르는 영역, 이름,
/// 명암비를 화면을 끝까지 내리며 확인한다.
typedef _Screen = ({String name, Size size, double scale});

const _screens = <_Screen>[
  (name: '320x568 x1', size: Size(320, 568), scale: 1),
  (name: '320x568 x2', size: Size(320, 568), scale: 2),
  (name: '852x393 x1', size: Size(852, 393), scale: 1),
  (name: '852x393 x2', size: Size(852, 393), scale: 2),
  (name: '568x320 x1', size: Size(568, 320), scale: 1),
  (name: '568x320 x2', size: Size(568, 320), scale: 2),
  (name: '393x852 x1', size: Size(393, 852), scale: 1),
];

Finder _key(String value) => find.byKey(Key(value));

List<GroupMember> _members(int count) => [
  FakeGroupRepository.me,
  for (var i = 1; i < count; i++)
    GroupMember(
      userId: 'u$i',
      displayName: '가나다라마바사아자차카타파하가나다라$i',
      role: GroupRole.member,
    ),
];

Group _group(int count, {bool isOwner = true}) => Group(
  id: 'g1',
  name: '아주아주긴우리집이름' * 3,
  myRole: isOwner ? GroupRole.owner : GroupRole.member,
  members: _members(count),
);

ShoppingItem _item(
  String id,
  String name, {
  String? quantity,
  bool isChecked = false,
  String? assigneeId,
}) => ShoppingItem(
  id: id,
  name: name,
  quantity: quantity,
  assigneeId: assigneeId,
  updatedAt: DateTime.utc(2026, 12, 24),
  checkedAt: isChecked ? DateTime.utc(2026, 12, 24) : null,
);

final String _longName = '아주긴물건이름' * 14 + '우유';
const _longQuantity = '스무 글자짜리 아주 긴 수량 표시 값임';

void main() {
  final problems = <String>[];
  final targets = <String, Size>{};

  void use(WidgetTester tester, _Screen screen, {bool reduce = false}) {
    problems.clear();
    targets.clear();
    addTearDown(tester.view.reset);
    tester.view
      ..physicalSize = screen.size
      ..devicePixelRatio = 1
      // 노치가 있는 휴대폰의 안전 영역.
      ..padding = switch (screen.size) {
        Size(:final width, :final height) when width > height =>
          const FakeViewPadding(left: 59, right: 59, bottom: 21),
        Size(width: 393) => const FakeViewPadding(top: 59, bottom: 34),
        _ => FakeViewPadding.zero,
      };
    tester.platformDispatcher.textScaleFactorTestValue = screen.scale;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: reduce);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  /// 누르는 영역. 스크롤에 일부가 가린 순간은 작게 보이므로, 화면을 내리며 본
  /// 것 중 가장 큰 크기로 판정한다.
  void measureTargets(WidgetTester tester) {
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (!node.isMergedIntoParent &&
          !data.flagsCollection.isHidden &&
          (data.hasAction(SemanticsAction.tap) ||
              data.hasAction(SemanticsAction.longPress)) &&
          data.label != 'Scrim') {
        final key = '${data.label}|${data.tooltip}';
        final old = targets[key] ?? Size.zero;
        // 확대(체크박스 1.4배)까지 반영한 화면 위의 크기.
        var rect = node.rect;
        for (SemanticsNode? n = node; n != null; n = n.parent) {
          if (n.transform case final transform?) {
            rect = MatrixUtils.transformRect(transform, rect);
          }
        }
        targets[key] = Size(
          rect.width > old.width ? rect.width : old.width,
          rect.height > old.height ? rect.height : old.height,
        );
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(
      tester
          .binding
          .renderViews
          .single
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
  }

  Future<void> guidelines(WidgetTester tester, String where) async {
    Object? error;
    while ((error = tester.takeException()) != null) {
      problems.add('$where: ${'$error'.split('\n').first}');
    }
    final semantics = tester.ensureSemantics();
    await tester.pump();
    for (final guideline in [
      labeledTapTargetGuideline,
      textContrastGuideline,
    ]) {
      // 명암비는 글자 1배의 세로 화면에서만 본다(색은 크기와 무관하다). 낮은
      // 화면에서는 고정 머리 아래에 반쯤 가린 글자를 재어 잘못 실패한다.
      if (guideline == textContrastGuideline &&
          (tester.platformDispatcher.textScaleFactor != 1 ||
              tester.view.physicalSize.width > 400)) {
        continue;
      }
      final result = await guideline.evaluate(tester);
      if (!result.passed) {
        problems.add('$where: ${result.reason}');
      }
    }
    measureTargets(tester);
    semantics.dispose();
  }

  /// 마지막 세로 스크롤(가장 위에 뜬 화면)을 끝까지 내리며 확인한다.
  Future<void> sweep(WidgetTester tester, String where) async {
    final vertical = find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .hitTestable();
    if (vertical.evaluate().isEmpty) {
      await guidelines(tester, where);
      return;
    }
    // 입력칸도 Scrollable 이므로 가장 큰 것을 고른다.
    ScrollableState? state;
    var height = 0.0;
    for (final element in vertical.evaluate()) {
      if (element.size!.height > height) {
        height = element.size!.height;
        state = (element as StatefulElement).state as ScrollableState;
      }
    }
    // 누른 직후에는 중간까지 내려가 있을 수 있어 맨 위부터 본다.
    final position = state!.position..jumpTo(0);
    await settle(tester);
    await guidelines(tester, '$where top');
    var step = 0;
    while (position.pixels < position.maxScrollExtent && step < 120) {
      step++;
      position.jumpTo(
        (position.pixels + height * .25).clamp(0, position.maxScrollExtent),
      );
      await settle(tester);
      await guidelines(tester, '$where scroll$step');
    }
    position.jumpTo(0);
    await settle(tester);
  }

  void report() {
    for (final MapEntry(key: name, value: size) in targets.entries) {
      if (size.width < 47.9 || size.height < 47.9) {
        problems.add('작은 누르는 영역 $size: $name');
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  }

  Future<void> openApp(
    WidgetTester tester, {
    Group? group,
    FakeAuthRepository? auth,
    String? location,
    FakeShoppingRepository? shopping,
    FakeListDirectory? directory,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...shoppingOverrides(
            shopping ?? FakeShoppingRepository(),
            directory: directory,
          ),
          authRepositoryProvider.overrideWith(
            (ref) async =>
                auth ??
                FakeAuthRepository(
                  status: FakeAuthRepository.signedIn,
                  serverName: '엄마',
                ),
          ),
          groupRepositoryProvider.overrideWith(
            (ref) async => FakeGroupRepository(server: [?group]),
          ),
        ],
        child: const NestApp(),
      ),
    );
    await settle(tester);
    if (location != null) await openRoute(tester, location);
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    if (_key(key).evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        _key(key),
        100,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
    }
    await tester.ensureVisible(_key(key));
    await settle(tester);
    await tester.tap(_key(key));
    await settle(tester);
  }

  Future<void> closeSheet(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await settle(tester);
  }

  for (final screen in _screens) {
    group(screen.name, () {
      testWidgets('그룹 목록(비어 있음)과 만들기 시트', (tester) async {
        use(tester, screen);
        await openApp(tester, location: AppRoutes.groups);
        await sweep(tester, 'groups empty');
        await tapKey(tester, 'groups.create');
        await sweep(tester, 'create sheet');
        report();
      });

      testWidgets('그룹 목록(있음)과 참여 시트', (tester) async {
        use(tester, screen);
        await openApp(tester, group: _group(6), location: AppRoutes.groups);
        await sweep(tester, 'groups list');
        await tapKey(tester, 'groups.join');
        await sweep(tester, 'join sheet');
        report();
      });

      testWidgets('그룹 상세(소유자, 코드 표시)와 삭제 확인', (tester) async {
        use(tester, screen);
        await openApp(tester, group: _group(6), location: '/groups/g1');
        await sweep(tester, 'group owner');
        await tapKey(tester, 'group.invite.show');
        await sweep(tester, 'group invite');
        await tapKey(tester, 'group.delete');
        await guidelines(tester, 'confirm dialog');
        report();
      });

      testWidgets('그룹 상세(구성원)', (tester) async {
        use(tester, screen);
        await openApp(
          tester,
          group: _group(2, isOwner: false),
          location: '/groups/g1',
        );
        await sweep(tester, 'group member');
        report();
      });

      testWidgets('로그인과 코드 입력', (tester) async {
        use(tester, screen);
        await openApp(
          tester,
          auth: FakeAuthRepository(),
          location: AppRoutes.account,
        );
        await sweep(tester, 'sign in');
        await tester.ensureVisible(_key('auth.email'));
        await settle(tester);
        await tester.enterText(_key('auth.email'), 'a@example.test');
        await settle(tester);
        await tapKey(tester, 'auth.submit');
        await sweep(tester, 'code');
        report();
      });

      testWidgets('계정, 이름 시트, 삭제 창', (tester) async {
        use(tester, screen);
        await openApp(tester, location: AppRoutes.account);
        await sweep(tester, 'account');
        await tapKey(tester, 'account.name');
        await sweep(tester, 'name sheet');
        await closeSheet(tester);
        await tapKey(tester, 'account.delete');
        await sweep(tester, 'delete dialog');
        report();
      });

      testWidgets('긴 이름과 수량의 목록, 고치기 시트, 목록 고르기', (tester) async {
        use(tester, screen);
        final members = [
          for (final m in _members(6))
            ListMember(userId: m.userId, displayName: m.displayName),
        ];
        await openApp(
          tester,
          shopping: FakeShoppingRepository(
            items: [
              _item('a', _longName, quantity: _longQuantity, assigneeId: 'u1'),
              _item('b', '우유', quantity: '2개'),
              _item(
                'c',
                _longName,
                quantity: _longQuantity,
                isChecked: true,
                assigneeId: 'u2',
              ),
            ],
          ),
          directory: FakeListDirectory(
            ShoppingLists(
              current: const GroupList('g1'),
              groups: [
                GroupListOption(
                  groupId: 'g1',
                  name: '아주아주긴우리집이름' * 3,
                  members: members,
                ),
              ],
            ),
          ),
        );
        await sweep(tester, 'shopping list');
        await tapKey(tester, 'shopping.listSwitcher');
        await sweep(tester, 'switcher');
        await closeSheet(tester);
        await tapKey(tester, 'shopping.item.b');
        await sweep(tester, 'edit sheet');
        report();
      });

      testWidgets('빈 목록', (tester) async {
        use(tester, screen);
        await openApp(tester);
        await sweep(tester, 'empty list');
        report();
      });

      testWidgets('축하 화면', (tester) async {
        use(tester, screen);
        await openApp(
          tester,
          shopping: FakeShoppingRepository(
            items: [_item('a', _longName, quantity: _longQuantity)],
          ),
        );
        final box = find.byType(Checkbox);
        if (box.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            box,
            80,
            scrollable: shoppingScrollable,
          );
        }
        await tester.ensureVisible(box);
        await settle(tester);
        await tester.tap(box);
        await tester.pumpAndSettle();
        expect(find.byType(CelebrationCard), findsOneWidget);
        await sweep(tester, 'celebration');
        report();
      });
    });
  }

  for (final count in [1, 5, 6, 20]) {
    for (final isOwner in [true, false]) {
      testWidgets('집 그림: 구성원 $count명, ${isOwner ? '소유자' : '구성원'}', (
        tester,
      ) async {
        use(tester, _screens.last);
        await openApp(
          tester,
          group: _group(count, isOwner: isOwner),
          location: '/groups/g1',
        );
        final house = find.byType(HouseScene);
        Finder inHouse(Finder finder) =>
            find.descendant(of: house, matching: finder);
        final faces = count > 5 ? 4 : count;
        expect(inHouse(find.byType(MemberAvatar)), findsNWidgets(faces));
        expect(
          inHouse(find.text('+${count - 4}')),
          count > 5 ? findsOneWidget : findsNothing,
        );
        expect(
          inHouse(find.byIcon(Icons.add_rounded)),
          findsNWidgets(isOwner && count < 5 ? 5 - count : 0),
        );
        final semantics = tester.ensureSemantics();
        await tester.pump();
        expect(
          find.bySemanticsLabel('빈 창문, 구성원 초대'),
          isOwner && count < 5 ? findsOneWidget : findsNothing,
        );
        semantics.dispose();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('동작 줄이기: 담기, 진행 막대, 축하, 창문이 바로 끝 상태다', (tester) async {
    use(tester, _screens.last, reduce: true);
    await openApp(
      tester,
      shopping: FakeShoppingRepository(
        items: [_item('a', '우유'), _item('b', '두부')],
      ),
    );
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 20));
    double scaleIn(Finder of) => tester
        .widget<ScaleTransition>(
          find.descendant(of: of, matching: find.byType(ScaleTransition)),
        )
        .scale
        .value;
    for (final element in find.byType(ShoppingItemTile).evaluate()) {
      expect(scaleIn(find.byWidget(element.widget)), 1);
    }
    double bar() => tester
        .widget<FractionallySizedBox>(find.byType(FractionallySizedBox))
        .widthFactor!;
    expect(bar(), .5);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 20));
    expect(scaleIn(find.byType(CelebrationCard)), 1);

    await openRoute(tester, AppRoutes.account);
    expect(tester.takeException(), isNull);
  });

  testWidgets('동작 줄이기: 집 창문의 불이 바로 켜진다', (tester) async {
    use(tester, _screens.last, reduce: true);
    await openApp(tester, group: _group(2));
    await tester.tap(_key('shopping.openGroups'));
    await settle(tester);
    await tester.tap(_key('groups.item.g1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    final colors = [
      for (final box in tester.widgetList<Container>(
        find.descendant(
          of: find.byType(HouseScene),
          matching: find.byType(Container),
        ),
      ))
        if (box.decoration case BoxDecoration(:final color, border: _?)) color,
    ];
    expect(colors.where((c) => c == const Color(0xFFFFE28A)), hasLength(2));
    await tester.pumpAndSettle();
  });

  Future<void> expectWindowsVisible(WidgetTester tester, Size size) async {
    use(tester, (name: 'x', size: size, scale: 1));
    await openApp(tester, group: _group(5), location: '/groups/g1');
    final house = tester.getRect(find.byType(HouseScene));
    final faces = find.descendant(
      of: find.byType(HouseScene),
      matching: find.byType(MemberAvatar),
    );
    expect(faces, findsNWidgets(5));
    for (var i = 0; i < 5; i++) {
      final face = tester.getRect(faces.at(i));
      final reason = '창문 $i $face 가 집 $house 밖';
      expect(face.top, greaterThanOrEqualTo(house.top), reason: reason);
      // 그림 아래 24 는 내용의 둥근 모서리가 덮는다.
      expect(face.bottom, lessThanOrEqualTo(house.bottom - 24), reason: reason);
    }
  }

  for (final size in const [
    Size(320, 600),
    Size(375, 667),
    Size(430, 932),
    Size(768, 1024),
  ]) {
    testWidgets('집 그림이 잘려도 창문은 모두 보인다: $size', (tester) async {
      await expectWindowsVisible(tester, size);
    });
  }

  testWidgets(
    '아이패드 가로에서도 창문은 모두 보인다',
    (tester) => expectWindowsVisible(tester, const Size(1024, 768)),
  );

  testWidgets('진행 막대의 빈 바탕이 남은 만큼 보인다', (tester) async {
    use(tester, _screens.last);
    await openApp(
      tester,
      shopping: FakeShoppingRepository(
        items: [_item('1', '우유'), _item('2', '두부', isChecked: true)],
      ),
    );
    final bar = find.byType(FractionallySizedBox);
    final track = tester.getSize(
      find.ancestor(of: bar, matching: find.byType(Container)).first,
    );
    // FractionallySizedBox 자신은 바탕만큼 넓으므로 칠한 상자를 잰다.
    final fill = tester.getSize(
      find.descendant(of: bar, matching: find.byType(DecoratedBox)),
    );
    debugPrint('QA 진행 막대 바탕 ${track.width}, 채움 ${fill.width}');
    expect(track.width, greaterThan(fill.width * 1.5));
  });
}
