// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'shopping_list_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 상태는 로컬 DB 의 변경 스트림으로만 바뀐다. 명령의 결과를 상태에 직접
/// 넣지 않는다.

@ProviderFor(ShoppingListNotifier)
final shoppingListProvider = ShoppingListNotifierFamily._();

/// 상태는 로컬 DB 의 변경 스트림으로만 바뀐다. 명령의 결과를 상태에 직접
/// 넣지 않는다.
final class ShoppingListNotifierProvider
    extends $StreamNotifierProvider<ShoppingListNotifier, List<ShoppingItem>> {
  /// 상태는 로컬 DB 의 변경 스트림으로만 바뀐다. 명령의 결과를 상태에 직접
  /// 넣지 않는다.
  ShoppingListNotifierProvider._({
    required ShoppingListNotifierFamily super.from,
    required ShoppingListRef super.argument,
  }) : super(
         retry: noRetry,
         name: r'shoppingListProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$shoppingListNotifierHash();

  @override
  String toString() {
    return r'shoppingListProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  ShoppingListNotifier create() => ShoppingListNotifier();

  @override
  bool operator ==(Object other) {
    return other is ShoppingListNotifierProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$shoppingListNotifierHash() =>
    r'd526ae48deb389cb49537f9f4a030f99681e7f82';

/// 상태는 로컬 DB 의 변경 스트림으로만 바뀐다. 명령의 결과를 상태에 직접
/// 넣지 않는다.

final class ShoppingListNotifierFamily extends $Family
    with
        $ClassFamilyOverride<
          ShoppingListNotifier,
          AsyncValue<List<ShoppingItem>>,
          List<ShoppingItem>,
          Stream<List<ShoppingItem>>,
          ShoppingListRef
        > {
  ShoppingListNotifierFamily._()
    : super(
        retry: noRetry,
        name: r'shoppingListProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 상태는 로컬 DB 의 변경 스트림으로만 바뀐다. 명령의 결과를 상태에 직접
  /// 넣지 않는다.

  ShoppingListNotifierProvider call(ShoppingListRef list) =>
      ShoppingListNotifierProvider._(argument: list, from: this);

  @override
  String toString() => r'shoppingListProvider';
}

/// 상태는 로컬 DB 의 변경 스트림으로만 바뀐다. 명령의 결과를 상태에 직접
/// 넣지 않는다.

abstract class _$ShoppingListNotifier
    extends $StreamNotifier<List<ShoppingItem>> {
  late final _$args = ref.$arg as ShoppingListRef;
  ShoppingListRef get list => _$args;

  Stream<List<ShoppingItem>> build(ShoppingListRef list);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AsyncValue<List<ShoppingItem>>, List<ShoppingItem>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<ShoppingItem>>, List<ShoppingItem>>,
              AsyncValue<List<ShoppingItem>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
