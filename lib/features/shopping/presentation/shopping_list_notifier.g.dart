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
final shoppingListProvider = ShoppingListNotifierProvider._();

/// 상태는 로컬 DB 의 변경 스트림으로만 바뀐다. 명령의 결과를 상태에 직접
/// 넣지 않는다.
final class ShoppingListNotifierProvider
    extends $StreamNotifierProvider<ShoppingListNotifier, List<ShoppingItem>> {
  /// 상태는 로컬 DB 의 변경 스트림으로만 바뀐다. 명령의 결과를 상태에 직접
  /// 넣지 않는다.
  ShoppingListNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'shoppingListProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$shoppingListNotifierHash();

  @$internal
  @override
  ShoppingListNotifier create() => ShoppingListNotifier();
}

String _$shoppingListNotifierHash() =>
    r'1f3d19653f3e2073d3771baf2cb1aa227c5f4190';

/// 상태는 로컬 DB 의 변경 스트림으로만 바뀐다. 명령의 결과를 상태에 직접
/// 넣지 않는다.

abstract class _$ShoppingListNotifier
    extends $StreamNotifier<List<ShoppingItem>> {
  Stream<List<ShoppingItem>> build();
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
    return element.handleCreate(ref, build);
  }
}
