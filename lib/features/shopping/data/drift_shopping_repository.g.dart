// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'drift_shopping_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(shoppingRepository)
final shoppingRepositoryProvider = ShoppingRepositoryProvider._();

final class ShoppingRepositoryProvider
    extends
        $FunctionalProvider<
          AsyncValue<ShoppingRepository>,
          ShoppingRepository,
          FutureOr<ShoppingRepository>
        >
    with
        $FutureModifier<ShoppingRepository>,
        $FutureProvider<ShoppingRepository> {
  ShoppingRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'shoppingRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$shoppingRepositoryHash();

  @$internal
  @override
  $FutureProviderElement<ShoppingRepository> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ShoppingRepository> create(Ref ref) {
    return shoppingRepository(ref);
  }
}

String _$shoppingRepositoryHash() =>
    r'bbb871bf066fa13e2f1b77c2da4475b0c008d6e5';
