// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database_path.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(databasePath)
final databasePathProvider = DatabasePathProvider._();

final class DatabasePathProvider
    extends $FunctionalProvider<AsyncValue<String>, String, FutureOr<String>>
    with $FutureModifier<String>, $FutureProvider<String> {
  DatabasePathProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'databasePathProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$databasePathHash();

  @$internal
  @override
  $FutureProviderElement<String> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<String> create(Ref ref) {
    return databasePath(ref);
  }
}

String _$databasePathHash() => r'4d7e0e16e843bb0e08d2bce0e9842c24235c5c10';
