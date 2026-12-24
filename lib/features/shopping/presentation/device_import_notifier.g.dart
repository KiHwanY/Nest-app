// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device_import_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 이 휴대폰 목록에서 [groupId] 로 가져올 수 있는 항목 수.

@ProviderFor(DeviceImportNotifier)
final deviceImportProvider = DeviceImportNotifierFamily._();

/// 이 휴대폰 목록에서 [groupId] 로 가져올 수 있는 항목 수.
final class DeviceImportNotifierProvider
    extends $StreamNotifierProvider<DeviceImportNotifier, int> {
  /// 이 휴대폰 목록에서 [groupId] 로 가져올 수 있는 항목 수.
  DeviceImportNotifierProvider._({
    required DeviceImportNotifierFamily super.from,
    required String super.argument,
  }) : super(
         retry: noRetry,
         name: r'deviceImportProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$deviceImportNotifierHash();

  @override
  String toString() {
    return r'deviceImportProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  DeviceImportNotifier create() => DeviceImportNotifier();

  @override
  bool operator ==(Object other) {
    return other is DeviceImportNotifierProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$deviceImportNotifierHash() =>
    r'4e5f6db83b68bed35b41ebd52b269bee5c90600d';

/// 이 휴대폰 목록에서 [groupId] 로 가져올 수 있는 항목 수.

final class DeviceImportNotifierFamily extends $Family
    with
        $ClassFamilyOverride<
          DeviceImportNotifier,
          AsyncValue<int>,
          int,
          Stream<int>,
          String
        > {
  DeviceImportNotifierFamily._()
    : super(
        retry: noRetry,
        name: r'deviceImportProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 이 휴대폰 목록에서 [groupId] 로 가져올 수 있는 항목 수.

  DeviceImportNotifierProvider call(String groupId) =>
      DeviceImportNotifierProvider._(argument: groupId, from: this);

  @override
  String toString() => r'deviceImportProvider';
}

/// 이 휴대폰 목록에서 [groupId] 로 가져올 수 있는 항목 수.

abstract class _$DeviceImportNotifier extends $StreamNotifier<int> {
  late final _$args = ref.$arg as String;
  String get groupId => _$args;

  Stream<int> build(String groupId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<int>, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<int>, int>,
              AsyncValue<int>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

@ProviderFor(importDismissed)
final importDismissedProvider = ImportDismissedFamily._();

final class ImportDismissedProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  ImportDismissedProvider._({
    required ImportDismissedFamily super.from,
    required String super.argument,
  }) : super(
         retry: noRetry,
         name: r'importDismissedProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$importDismissedHash();

  @override
  String toString() {
    return r'importDismissedProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    final argument = this.argument as String;
    return importDismissed(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is ImportDismissedProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$importDismissedHash() => r'3ba5f55e72a61a079a4e04786abfcf5c0386a6f0';

final class ImportDismissedFamily extends $Family
    with $FunctionalFamilyOverride<Stream<bool>, String> {
  ImportDismissedFamily._()
    : super(
        retry: noRetry,
        name: r'importDismissedProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  ImportDismissedProvider call(String groupId) =>
      ImportDismissedProvider._(argument: groupId, from: this);

  @override
  String toString() => r'importDismissedProvider';
}
