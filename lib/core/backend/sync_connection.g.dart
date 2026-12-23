// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_connection.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 서버 설정이 없으면 아무것도 하지 않는다.

@ProviderFor(syncConnection)
final syncConnectionProvider = SyncConnectionProvider._();

/// 서버 설정이 없으면 아무것도 하지 않는다.

final class SyncConnectionProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// 서버 설정이 없으면 아무것도 하지 않는다.
  SyncConnectionProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'syncConnectionProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncConnectionHash();

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    return syncConnection(ref);
  }
}

String _$syncConnectionHash() => r'3c805938fa84d303a5aae82a4028f1648f0d2f0f';
