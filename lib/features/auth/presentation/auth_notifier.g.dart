// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 상태는 로그인 상태 스트림으로만 바뀐다. 명령은 실패한 이유를 돌려주고,
/// 성공하면 null 이다.

@ProviderFor(AuthNotifier)
final authProvider = AuthNotifierProvider._();

/// 상태는 로그인 상태 스트림으로만 바뀐다. 명령은 실패한 이유를 돌려주고,
/// 성공하면 null 이다.
final class AuthNotifierProvider
    extends $StreamNotifierProvider<AuthNotifier, AuthStatus> {
  /// 상태는 로그인 상태 스트림으로만 바뀐다. 명령은 실패한 이유를 돌려주고,
  /// 성공하면 null 이다.
  AuthNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'authProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$authNotifierHash();

  @$internal
  @override
  AuthNotifier create() => AuthNotifier();
}

String _$authNotifierHash() => r'66ab0df0b736c07d212c28214cbc12194e22341a';

/// 상태는 로그인 상태 스트림으로만 바뀐다. 명령은 실패한 이유를 돌려주고,
/// 성공하면 null 이다.

abstract class _$AuthNotifier extends $StreamNotifier<AuthStatus> {
  Stream<AuthStatus> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<AuthStatus>, AuthStatus>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<AuthStatus>, AuthStatus>,
              AsyncValue<AuthStatus>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// 로컬에 저장된 내 이름.

@ProviderFor(displayName)
final displayNameProvider = DisplayNameProvider._();

/// 로컬에 저장된 내 이름.

final class DisplayNameProvider
    extends $FunctionalProvider<AsyncValue<String?>, String?, Stream<String?>>
    with $FutureModifier<String?>, $StreamProvider<String?> {
  /// 로컬에 저장된 내 이름.
  DisplayNameProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'displayNameProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$displayNameHash();

  @$internal
  @override
  $StreamProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<String?> create(Ref ref) {
    return displayName(ref);
  }
}

String _$displayNameHash() => r'e270dd7512a1e4c0c69313b0b83c8422eb51e355';

@ProviderFor(signedInUserId)
final signedInUserIdProvider = SignedInUserIdProvider._();

final class SignedInUserIdProvider
    extends $FunctionalProvider<String?, String?, String?>
    with $Provider<String?> {
  SignedInUserIdProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'signedInUserIdProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$signedInUserIdHash();

  @$internal
  @override
  $ProviderElement<String?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  String? create(Ref ref) {
    return signedInUserId(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$signedInUserIdHash() => r'dc1f90b9845b298a01d5146aa535159a4f513f55';

/// 로그인한 사용자가 바뀔 때마다 서버의 이름을 로컬에 반영한다. 결과는
/// [displayName] 으로만 전달된다.

@ProviderFor(profileRefresh)
final profileRefreshProvider = ProfileRefreshProvider._();

/// 로그인한 사용자가 바뀔 때마다 서버의 이름을 로컬에 반영한다. 결과는
/// [displayName] 으로만 전달된다.

final class ProfileRefreshProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// 로그인한 사용자가 바뀔 때마다 서버의 이름을 로컬에 반영한다. 결과는
  /// [displayName] 으로만 전달된다.
  ProfileRefreshProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'profileRefreshProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$profileRefreshHash();

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    return profileRefresh(ref);
  }
}

String _$profileRefreshHash() => r'5c8372501babf87e47c6033f3bd7ec82824740ed';
