import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/groups/data/group_cache.dart';

import '../../../support/fake_backend.dart';
import '../../../support/test_database.dart';

void main() {
  test('두 계정이 함께 속한 그룹이라도 이전 계정의 사본은 보이지 않는다', () async {
    final database = await openTestDatabase(createTemporaryDatabasePath());
    addTearDown(database.close);
    final cache = GroupCache(database);

    // 구성원 여부만으로는 걸러지지 않으므로 계정 조건이 있어야 한다.
    await cache.replace('a', [
      groupRow('g1', '우리집', members: {'a': '엄마', 'c': '삼촌'}),
    ], canWrite: () => true);

    expect(await cache.watch('a').first, hasLength(1));
    expect(await cache.watch('c').first, isEmpty);
  });
}
