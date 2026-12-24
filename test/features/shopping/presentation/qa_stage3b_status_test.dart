import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/app.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_engine.dart';

import '../../../support/fake_list_directory.dart';
import '../../../support/fake_shopping_repository.dart';
import '../../../support/fake_sync_engine.dart';

/// AC21: 상태마다 문구 하나를 320x568, 글자 2배에서 확인한다.
void main() {
  const synced = FakeSyncEngine.synced;
  final cases = <String, (SyncState, int)>{
    '목록을 받는 중이에요': (synced.copyWith(hasSynced: false), 0),
    '오프라인 · 보낼 변경 123개': (
      synced.copyWith(phase: SyncPhase.offline, pendingRecords: 123),
      0,
    ),
    '변경 123개 보내는 중': (synced.copyWith(pendingRecords: 123), 0),
    '동기화에 문제가 있어요 · 보낼 변경 123개': (
      synced.copyWith(phase: SyncPhase.failed, pendingRecords: 123),
      0,
    ),
    '보내지 못한 변경 1개': (synced, 1),
  };

  for (final MapEntry(key: label, value: (state, rejected)) in cases.entries) {
    testWidgets('작은 화면 2배 글자: $label', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view
        ..physicalSize = const Size(640, 1136)
        ..devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final engine = FakeSyncEngine()
        ..state = state
        ..rejections = [
          for (var i = 0; i < rejected; i++)
            const SyncRejection(
              table: 'shopping_items',
              recordId: '1',
              kind: MutationKind.put,
              reason: 'not_allowed',
              data: {'name': '우유'},
            ),
        ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: shoppingOverrides(
            FakeShoppingRepository(),
            engine: engine,
            directory: FakeListDirectory(
              const ShoppingLists(
                current: GroupList('g1'),
                groups: [
                  GroupListOption(groupId: 'g1', name: '우리집', members: []),
                ],
              ),
            ),
          ),
          child: const NestApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(label), findsOneWidget);
      expect(find.byKey(const Key('shopping.sync')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  }

  testWidgets('작은 화면 2배 글자: 내보내진 뒤 이 휴대폰 목록의 안내와 거부 줄', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.view
      ..physicalSize = const Size(640, 1136)
      ..devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: shoppingOverrides(
          FakeShoppingRepository(),
          engine: FakeSyncEngine()
            ..rejections = const [
              SyncRejection(
                table: 'shopping_items',
                recordId: '1',
                kind: MutationKind.put,
                reason: 'not_allowed',
                data: {'name': '우유'},
              ),
            ],
          directory: FakeListDirectory(
            const ShoppingLists(current: DeviceList(), isLost: true),
          ),
        ),
        child: const NestApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('shopping.lost.dismiss')), findsOneWidget);
    expect(find.text('보내지 못한 변경 1개'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });
}
