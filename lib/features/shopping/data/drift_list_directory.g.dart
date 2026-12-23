// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'drift_list_directory.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(listDirectory)
final listDirectoryProvider = ListDirectoryProvider._();

final class ListDirectoryProvider
    extends
        $FunctionalProvider<
          AsyncValue<ListDirectory>,
          ListDirectory,
          FutureOr<ListDirectory>
        >
    with $FutureModifier<ListDirectory>, $FutureProvider<ListDirectory> {
  ListDirectoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'listDirectoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$listDirectoryHash();

  @$internal
  @override
  $FutureProviderElement<ListDirectory> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<ListDirectory> create(Ref ref) {
    return listDirectory(ref);
  }
}

String _$listDirectoryHash() => r'823f178937a0d00a3ae57d00ea0d122421e82955';
