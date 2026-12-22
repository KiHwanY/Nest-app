import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/v7monotonic.dart';

part 'id_generator.g.dart';

abstract interface class IdGenerator {
  /// 소문자 36자 UUID v7 을 만든다. 같은 인스턴스가 만든 ID 는 생성 순서대로
  /// 정렬된다. (단, 기기 시계가 10초 넘게 뒤로 가면 순서가 다시 시작된다)
  String newId();
}

final class UuidV7IdGenerator implements IdGenerator {
  final UuidV7Monotonic _generator = UuidV7Monotonic();

  @override
  String newId() => _generator.generate();
}

@Riverpod(keepAlive: true)
IdGenerator idGenerator(Ref ref) => UuidV7IdGenerator();
