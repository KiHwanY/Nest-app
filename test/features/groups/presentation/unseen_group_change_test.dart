import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/features/groups/data/supabase_group_repository.dart';
import 'package:nest/features/groups/domain/group.dart';
import 'package:nest/features/groups/presentation/groups_notifier.dart';

import '../../../support/fake_group_repository.dart';

const _home = Group(
  id: 'g1',
  name: '우리집',
  myRole: GroupRole.owner,
  members: [],
);

void main() {
  /// 가짜 시계로 시간을 보내려고 testWidgets 를 쓴다.
  Future<ProviderContainer> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          groupRepositoryProvider.overrideWith(
            (ref) async => FakeGroupRepository(server: [_home]),
          ),
        ],
        child: Consumer(
          builder: (_, ref, _) {
            ref.watch(unseenGroupChangeProvider('a'));
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 10));
    return ProviderScope.containerOf(tester.element(find.byType(Consumer)));
  }

  testWidgets('이미 도착한 변경이면 알리지 않는다', (tester) async {
    final container = await open(tester);
    container
        .read(unseenGroupChangeProvider('a').notifier)
        .add((groups) => groups.isNotEmpty);
    expect(container.read(unseenGroupChangeProvider('a')), isFalse);
  });

  testWidgets('끝내 확인되지 않는 변경은 1분 뒤에 그만 알린다', (tester) async {
    final container = await open(tester);
    container
        .read(unseenGroupChangeProvider('a').notifier)
        .add((groups) => false);
    expect(container.read(unseenGroupChangeProvider('a')), isTrue);
    await tester.pump(const Duration(seconds: 59));
    expect(container.read(unseenGroupChangeProvider('a')), isTrue);
    await tester.pump(const Duration(seconds: 1));
    expect(container.read(unseenGroupChangeProvider('a')), isFalse);
  });
}
