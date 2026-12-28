// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'drift_device_list_importer.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(deviceListImporter)
final deviceListImporterProvider = DeviceListImporterProvider._();

final class DeviceListImporterProvider
    extends
        $FunctionalProvider<
          AsyncValue<DeviceListImporter>,
          DeviceListImporter,
          FutureOr<DeviceListImporter>
        >
    with
        $FutureModifier<DeviceListImporter>,
        $FutureProvider<DeviceListImporter> {
  DeviceListImporterProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'deviceListImporterProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deviceListImporterHash();

  @$internal
  @override
  $FutureProviderElement<DeviceListImporter> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<DeviceListImporter> create(Ref ref) {
    return deviceListImporter(ref);
  }
}

String _$deviceListImporterHash() =>
    r'8c75ea4e10042f4f3c3a907ef97ed72dff470e37';
