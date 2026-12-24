// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(syncEngine)
final syncEngineProvider = SyncEngineProvider._();

final class SyncEngineProvider
    extends
        $FunctionalProvider<
          AsyncValue<SyncEngine>,
          SyncEngine,
          FutureOr<SyncEngine>
        >
    with $FutureModifier<SyncEngine>, $FutureProvider<SyncEngine> {
  SyncEngineProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'syncEngineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncEngineHash();

  @$internal
  @override
  $FutureProviderElement<SyncEngine> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<SyncEngine> create(Ref ref) {
    return syncEngine(ref);
  }
}

String _$syncEngineHash() => r'85f16b052d1c030c05a430db5921c5301c96053b';

@ProviderFor(syncState)
final syncStateProvider = SyncStateProvider._();

final class SyncStateProvider
    extends
        $FunctionalProvider<AsyncValue<SyncState>, SyncState, Stream<SyncState>>
    with $FutureModifier<SyncState>, $StreamProvider<SyncState> {
  SyncStateProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'syncStateProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncStateHash();

  @$internal
  @override
  $StreamProviderElement<SyncState> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<SyncState> create(Ref ref) {
    return syncState(ref);
  }
}

String _$syncStateHash() => r'2f6a5a5fe083e92e9f20aad67f66cec59707557b';

@ProviderFor(syncRejections)
final syncRejectionsProvider = SyncRejectionsProvider._();

final class SyncRejectionsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<SyncRejection>>,
          List<SyncRejection>,
          Stream<List<SyncRejection>>
        >
    with
        $FutureModifier<List<SyncRejection>>,
        $StreamProvider<List<SyncRejection>> {
  SyncRejectionsProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'syncRejectionsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncRejectionsHash();

  @$internal
  @override
  $StreamProviderElement<List<SyncRejection>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<SyncRejection>> create(Ref ref) {
    return syncRejections(ref);
  }
}

String _$syncRejectionsHash() => r'7031d1da88250a36d1301aa0dce16ed44b89b732';
