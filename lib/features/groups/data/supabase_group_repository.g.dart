// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'supabase_group_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 로그인한 화면에서만 읽으므로 서버 설정이 없는 경우는 오류로 둔다.

@ProviderFor(groupRepository)
final groupRepositoryProvider = GroupRepositoryProvider._();

/// 로그인한 화면에서만 읽으므로 서버 설정이 없는 경우는 오류로 둔다.

final class GroupRepositoryProvider
    extends
        $FunctionalProvider<
          AsyncValue<GroupRepository>,
          GroupRepository,
          FutureOr<GroupRepository>
        >
    with $FutureModifier<GroupRepository>, $FutureProvider<GroupRepository> {
  /// 로그인한 화면에서만 읽으므로 서버 설정이 없는 경우는 오류로 둔다.
  GroupRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: noRetry,
        name: r'groupRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$groupRepositoryHash();

  @$internal
  @override
  $FutureProviderElement<GroupRepository> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<GroupRepository> create(Ref ref) {
    return groupRepository(ref);
  }
}

String _$groupRepositoryHash() => r'fc3402d7f2e65f9859f0d17ab072703c6e7bf661';
