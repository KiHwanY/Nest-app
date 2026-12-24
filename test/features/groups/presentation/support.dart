import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/core/router/app_routes.dart';
import 'package:nest/features/auth/data/supabase_auth_repository.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';

import '../../../support/fake_auth_repository.dart';
import '../../../support/fake_group_repository.dart';
import '../../../support/fake_list_directory.dart';
import '../../../support/fake_shopping_repository.dart';
import '../../../support/pump_app.dart';

Finder key(String value) => find.byKey(Key(value));

extension GroupsApp on WidgetTester {
  /// 이름까지 정한 사용자로 [location] 을 연다.
  Future<void> openGroups(
    FakeGroupRepository groups, {
    String location = AppRoutes.groups,
    FakeAuthRepository? auth,
    FakeShoppingRepository? shopping,
    FakeListDirectory? directory,
  }) async {
    await pumpWidget(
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
          groupRepositoryProvider.overrideWith((ref) async => groups),
        ],
        child: const NestApp(),
      ),
    );
    await settle(this);
    await openRoute(this, location);
  }

  Future<void> tapAndSettle(String name) async {
    // 큰 글자에서는 화면 밖에 있어 아직 만들어지지 않았을 수 있다.
    if (key(name).evaluate().isEmpty) {
      await scrollUntilVisible(
        key(name),
        100,
        scrollable: find.byType(Scrollable).hitTestable().first,
      );
    }
    await ensureVisible(key(name));
    await pump();
    await tap(key(name));
    await settle(this);
  }

  void useSmallScreenWithLargeText() {
    view
      ..physicalSize = const Size(640, 1136)
      ..devicePixelRatio = 2;
    platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(view.reset);
    addTearDown(platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> expectAccessible() async {
    final semantics = ensureSemantics();
    await expectLater(this, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(this, meetsGuideline(androidTapTargetGuideline));
    semantics.dispose();
  }
}
