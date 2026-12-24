// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sync_notice.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 상태 줄에 보일 것. 정상이면 null. 잠깐 끊기거나 금방 끝나는 전송은 보이지
/// 않는다.

@ProviderFor(SyncNoticeNotifier)
final syncNoticeProvider = SyncNoticeNotifierProvider._();

/// 상태 줄에 보일 것. 정상이면 null. 잠깐 끊기거나 금방 끝나는 전송은 보이지
/// 않는다.
final class SyncNoticeNotifierProvider
    extends $NotifierProvider<SyncNoticeNotifier, SyncNotice?> {
  /// 상태 줄에 보일 것. 정상이면 null. 잠깐 끊기거나 금방 끝나는 전송은 보이지
  /// 않는다.
  SyncNoticeNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'syncNoticeProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$syncNoticeNotifierHash();

  @$internal
  @override
  SyncNoticeNotifier create() => SyncNoticeNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SyncNotice? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SyncNotice?>(value),
    );
  }
}

String _$syncNoticeNotifierHash() =>
    r'96b040a8da43611e4a8837c239bdb982446aafdb';

/// 상태 줄에 보일 것. 정상이면 null. 잠깐 끊기거나 금방 끝나는 전송은 보이지
/// 않는다.

abstract class _$SyncNoticeNotifier extends $Notifier<SyncNotice?> {
  SyncNotice? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SyncNotice?, SyncNotice?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SyncNotice?, SyncNotice?>,
              SyncNotice?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
