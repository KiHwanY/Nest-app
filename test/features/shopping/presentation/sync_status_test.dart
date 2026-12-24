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

const _group = ShoppingLists(
  current: GroupList('g1'),
  groups: [GroupListOption(groupId: 'g1', name: '우리집', members: [])],
);
const SyncState _synced = FakeSyncEngine.synced;

SyncRejection _rejection(String id, String name, String reason) =>
    SyncRejection(
      table: 'shopping_items',
      recordId: id,
      kind: MutationKind.put,
      reason: reason,
      data: {'name': name, 'quantity': '2개'},
    );

Finder _key(String value) => find.byKey(Key(value));
final Finder _bar = _key('shopping.sync');

void main() {
  late FakeSyncEngine engine;
  late FakeShoppingRepository device;

  setUp(() {
    engine = FakeSyncEngine();
    device = FakeShoppingRepository();
  });

  Future<void> open(WidgetTester tester, {ShoppingLists lists = _group}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: shoppingOverrides(
          device,
          byGroup: {'g1': FakeShoppingRepository()},
          directory: FakeListDirectory(lists),
          engine: engine,
        ),
        child: const NestApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> set(WidgetTester tester, SyncState state) async {
    engine.state = state;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
  }

  testWidgets('정상이거나 이 휴대폰 목록이면 아무것도 보이지 않는다', (tester) async {
    await open(tester);
    expect(_bar, findsNothing);
    expect(_key('shopping.empty'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    engine.state = _synced.copyWith(phase: SyncPhase.failed);
    await open(tester, lists: _group.copyWith(current: const DeviceList()));
    expect(_bar, findsNothing);
  });

  testWidgets('이 휴대폰 목록에서도 거부된 변경은 볼 수 있다', (tester) async {
    engine
      ..state = _synced.copyWith(phase: SyncPhase.failed)
      ..rejections = [_rejection('1', '우유', 'not_allowed')];
    await open(tester, lists: const ShoppingLists(current: DeviceList()));
    expect(find.text('보내지 못한 변경 1개'), findsOneWidget);
    await tester.tap(_key('shopping.sync.showRejections'));
    await tester.pumpAndSettle();
    await tester.tap(_key('shopping.sync.keep.1'));
    await tester.pumpAndSettle();
    expect(device.visible.single.name, '우유');
    expect(_bar, findsNothing);
  });

  testWidgets('다 받기 전에는 "살 물건이 없어요" 라고 하지 않는다', (tester) async {
    engine.state = _synced.copyWith(hasSynced: false);
    await open(tester);
    expect(find.text('목록을 받는 중이에요'), findsOneWidget);
    expect(_key('shopping.empty'), findsNothing);
    await set(tester, _synced);
    expect(_bar, findsNothing);
    expect(_key('shopping.empty'), findsOneWidget);
  });

  testWidgets('오프라인은 5초 이어져야 보이고, 재시도하는 동안에도 남는다', (tester) async {
    await open(tester);
    final offline = _synced.copyWith(
      phase: SyncPhase.offline,
      pendingRecords: 3,
    );
    await set(tester, offline);
    await tester.pump(const Duration(seconds: 4));
    expect(_bar, findsNothing);
    await set(tester, offline.copyWith(phase: SyncPhase.connecting));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('오프라인 · 보낼 변경 3개'), findsOneWidget);
    await set(tester, offline.copyWith(pendingRecords: 0));
    expect(find.text('오프라인'), findsOneWidget);

    await set(tester, _synced);
    expect(_bar, findsNothing);
    // 다시 끊기면 처음부터 센다.
    await set(tester, offline);
    await tester.pump(const Duration(seconds: 4));
    expect(_bar, findsNothing);
  });

  testWidgets('전송은 2초 넘게 걸릴 때만 보인다', (tester) async {
    await open(tester);
    await set(tester, _synced.copyWith(pendingRecords: 3));
    await tester.pump(const Duration(seconds: 1));
    expect(_bar, findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('변경 3개 보내는 중'), findsOneWidget);
    await set(tester, _synced);
    expect(_bar, findsNothing);
  });

  testWidgets('서버 문제는 바로 보이고 다시 시도할 수 있다', (tester) async {
    engine.rejections = [_rejection('1', '우유', 'invalid')];
    await open(tester);
    await set(
      tester,
      _synced.copyWith(phase: SyncPhase.failed, pendingRecords: 3),
    );
    expect(find.text('동기화에 문제가 있어요 · 보낼 변경 3개'), findsOneWidget);
    await tester.tap(_key('shopping.sync.retry'));
    await tester.pump();
    expect(engine.calls, contains('restart'));
  });

  testWidgets('거부된 항목을 보고 확인하면 사라진다', (tester) async {
    engine
      ..state = _synced.copyWith(lastSyncedAt: DateTime(2026, 12, 24, 9, 5))
      ..rejections = [
        _rejection('1', '우유', 'not_allowed'),
        _rejection('2', '계란', 'limit_reached'),
      ];
    await open(tester);
    expect(find.text('보내지 못한 변경 2개'), findsOneWidget);
    await tester.tap(_key('shopping.sync.showRejections'));
    await tester.pumpAndSettle();
    expect(find.text('12월 24일 09:05'), findsOneWidget);
    expect(find.text('우유 · 2개'), findsOneWidget);
    expect(find.text('그룹의 항목이 너무 많아 저장되지 않았어요'), findsOneWidget);

    await tester.tap(_key('shopping.sync.dismissAll'));
    await tester.pumpAndSettle();
    expect(engine.rejections, isEmpty);
    expect(_bar, findsNothing);
    expect(find.text('우유 · 2개'), findsNothing);
  });

  testWidgets('거부된 추가는 이 휴대폰 목록에 담을 수 있다', (tester) async {
    engine.rejections = [
      _rejection('1', '우유', 'not_allowed'),
      _rejection('2', '계란', 'invalid').copyWith(kind: MutationKind.patch),
    ];
    await open(tester);
    await tester.tap(_key('shopping.sync.showRejections'));
    await tester.pumpAndSettle();
    expect(find.text('우유 · 2개'), findsOneWidget);
    expect(_key('shopping.sync.keep.2'), findsNothing);

    await tester.tap(_key('shopping.sync.keep.1'));
    await tester.tap(_key('shopping.sync.keep.1'));
    await tester.pumpAndSettle();
    expect(device.visible.map((item) => (item.name, item.quantity)), [
      ('우유', '2개'),
    ]);
    expect(engine.rejections.single.recordId, '2');

    device.writeError = Exception('저장 실패');
    engine.rejections = [_rejection('3', '두부', 'not_allowed')];
    await tester.pumpAndSettle();
    await tester.tap(_key('shopping.sync.keep.3'));
    await tester.pumpAndSettle();
    expect(engine.rejections, hasLength(1), reason: '담지 못하면 기록을 남긴다');
    expect(find.text('담지 못했어요. 다시 시도해 주세요'), findsOneWidget);
  });

  testWidgets('연결이 오래 걸려도 오프라인으로 보인다', (tester) async {
    await open(tester);
    await set(tester, _synced.copyWith(phase: SyncPhase.connecting));
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('오프라인'), findsOneWidget);
  });

  testWidgets('숫자만 바뀌면 새로 읽지 않고, 종류가 바뀌면 읽는다', (tester) async {
    final semantics = tester.ensureSemantics();
    final live = find.semantics.byPredicate(
      (node) => node.getSemanticsData().flagsCollection.isLiveRegion,
    );
    String label() => live.evaluate().single.label;
    await open(tester);
    final labels = <String>[];
    for (final count in [3, 2, 1]) {
      await set(
        tester,
        _synced.copyWith(phase: SyncPhase.failed, pendingRecords: count),
      );
      expect(find.text('동기화에 문제가 있어요 · 보낼 변경 $count개'), findsOneWidget);
      labels.add(label());
    }
    expect(labels, List.filled(3, '동기화 문제'));
    await set(tester, _synced.copyWith(hasSynced: false));
    expect(label(), '받는 중');
    semantics.dispose();
  });

  testWidgets('작은 화면과 2배 글자에서도 넘치지 않고 누를 수 있다', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.view
      ..physicalSize = const Size(640, 1136)
      ..devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    engine.state = _synced.copyWith(
      phase: SyncPhase.failed,
      pendingRecords: 123,
    );
    await open(tester);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    engine
      ..state = _synced
      ..rejections = [_rejection('1', '아주 긴 이름의 물건' * 5, 'invalid')];
    await tester.pumpAndSettle();
    await tester.tap(_key('shopping.sync.details'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });
}
