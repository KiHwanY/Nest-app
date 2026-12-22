// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'backend_client.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(backendConfig)
final backendConfigProvider = BackendConfigProvider._();

final class BackendConfigProvider
    extends $FunctionalProvider<BackendConfig?, BackendConfig?, BackendConfig?>
    with $Provider<BackendConfig?> {
  BackendConfigProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'backendConfigProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backendConfigHash();

  @$internal
  @override
  $ProviderElement<BackendConfig?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  BackendConfig? create(Ref ref) {
    return backendConfig(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BackendConfig? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BackendConfig?>(value),
    );
  }
}

String _$backendConfigHash() => r'339756a8f8b93253fed6f4da11fc2a1418aeddcb';

/// 서버 설정이 없으면 null. 장보기는 이 값을 기다리지 않는다.

@ProviderFor(backendClient)
final backendClientProvider = BackendClientProvider._();

/// 서버 설정이 없으면 null. 장보기는 이 값을 기다리지 않는다.

final class BackendClientProvider
    extends
        $FunctionalProvider<
          AsyncValue<SupabaseClient?>,
          SupabaseClient?,
          FutureOr<SupabaseClient?>
        >
    with $FutureModifier<SupabaseClient?>, $FutureProvider<SupabaseClient?> {
  /// 서버 설정이 없으면 null. 장보기는 이 값을 기다리지 않는다.
  BackendClientProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'backendClientProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$backendClientHash();

  @$internal
  @override
  $FutureProviderElement<SupabaseClient?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<SupabaseClient?> create(Ref ref) {
    return backendClient(ref);
  }
}

String _$backendClientHash() => r'3413737c5a5d69ef84a94e1bae1f6e6366d42586';
