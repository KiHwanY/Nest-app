// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'drift_shopping_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(shoppingRepository)
final shoppingRepositoryProvider = ShoppingRepositoryFamily._();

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
  ShoppingRepositoryProvider._({
    required ShoppingRepositoryFamily super.from,
    required ShoppingListRef super.argument,
  }) : super(
         retry: noRetry,
         name: r'shoppingRepositoryProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$shoppingRepositoryHash();

  @override
  String toString() {
    return r'shoppingRepositoryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<ShoppingRepository> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ShoppingRepository> create(Ref ref) {
    final argument = this.argument as ShoppingListRef;
    return shoppingRepository(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ShoppingRepositoryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$shoppingRepositoryHash() =>
    r'f1b0df1cb56afea75e537eef90e52492996ec8be';

final class ShoppingRepositoryFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<ShoppingRepository>,
          ShoppingListRef
        > {
  ShoppingRepositoryFamily._()
    : super(
        retry: noRetry,
        name: r'shoppingRepositoryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  ShoppingRepositoryProvider call(ShoppingListRef list) =>
      ShoppingRepositoryProvider._(argument: list, from: this);

  @override
  String toString() => r'shoppingRepositoryProvider';
}
