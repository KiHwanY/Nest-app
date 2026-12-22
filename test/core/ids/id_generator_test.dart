import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/ids/id_generator.dart';

void main() {
  final uuidV7 = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  test('1,000개의 ID가 v7 형식이고 고유하며 생성 순서대로 정렬된다', () {
    final generator = UuidV7IdGenerator();

    final ids = List.generate(1000, (_) => generator.newId());

    expect(ids, everyElement(matches(uuidV7)));
    expect(ids.toSet(), hasLength(1000));
    expect(ids, orderedEquals([...ids]..sort()));
  });

  test('provider는 같은 생성기를 계속 제공한다', () async {
    final container = ProviderContainer.test();

    final first = container.read(idGeneratorProvider);
    // 구독이 없는 provider 가 정리될 틈을 준다. keepAlive 가 빠지면 여기서 걸린다.
    await container.pump();

    expect(first, isA<UuidV7IdGenerator>());
    expect(container.read(idGeneratorProvider), same(first));
  });
}
