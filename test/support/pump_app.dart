import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/app.dart';
import 'package:nest/core/router/app_router.dart';

/// 진행 표시가 계속 돌거나 타이머가 있으면 pumpAndSettle 을 쓸 수 없다.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// 앱이 열린 뒤 [location] 으로 바로 간다.
Future<void> openRoute(WidgetTester tester, String location) async {
  ProviderScope.containerOf(tester.element(find.byType(NestApp)))
      .read(appRouterProvider)
      .go(location);
  await settle(tester);
}

/// 장보기 목록의 스크롤. 입력칸도 Scrollable 이라 종류만으로는 고를 수 없다.
final Finder shoppingScrollable = find
    .descendant(
      of: find.byKey(const Key('shopping.scroll')),
      matching: find.byType(Scrollable),
    )
    .first;
