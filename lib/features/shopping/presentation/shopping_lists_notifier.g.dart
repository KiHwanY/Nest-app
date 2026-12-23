// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'shopping_lists_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(ShoppingListsNotifier)
final shoppingListsProvider = ShoppingListsNotifierProvider._();

final class ShoppingListsNotifierProvider
    extends $StreamNotifierProvider<ShoppingListsNotifier, ShoppingLists> {
  ShoppingListsNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'shoppingListsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$shoppingListsNotifierHash();

  @$internal
  @override
  ShoppingListsNotifier create() => ShoppingListsNotifier();
}

String _$shoppingListsNotifierHash() =>
    r'e21929058c37448bfc5c0d7d43e9cf02f011e75d';

abstract class _$ShoppingListsNotifier extends $StreamNotifier<ShoppingLists> {
  Stream<ShoppingLists> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<ShoppingLists>, ShoppingLists>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<ShoppingLists>, ShoppingLists>,
              AsyncValue<ShoppingLists>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
