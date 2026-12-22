// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'groups_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 목록은 로컬 캐시로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
/// 끝까지 진행된다.

@ProviderFor(GroupsNotifier)
final groupsProvider = GroupsNotifierFamily._();

/// 목록은 로컬 캐시로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
/// 끝까지 진행된다.
final class GroupsNotifierProvider
    extends $StreamNotifierProvider<GroupsNotifier, List<Group>> {
  /// 목록은 로컬 캐시로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
  /// 끝까지 진행된다.
  GroupsNotifierProvider._({
    required GroupsNotifierFamily super.from,
    required String super.argument,
  }) : super(
         retry: noRetry,
         name: r'groupsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$groupsNotifierHash();

  @override
  String toString() {
    return r'groupsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  GroupsNotifier create() => GroupsNotifier();

  @override
  bool operator ==(Object other) {
    return other is GroupsNotifierProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$groupsNotifierHash() => r'3e8fdff5aab6c1fb1d5d2ab115d3910c15292916';

/// 목록은 로컬 캐시로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
/// 끝까지 진행된다.

final class GroupsNotifierFamily extends $Family
    with
        $ClassFamilyOverride<
          GroupsNotifier,
          AsyncValue<List<Group>>,
          List<Group>,
          Stream<List<Group>>,
          String
        > {
  GroupsNotifierFamily._()
    : super(
        retry: noRetry,
        name: r'groupsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 목록은 로컬 캐시로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
  /// 끝까지 진행된다.

  GroupsNotifierProvider call(String userId) =>
      GroupsNotifierProvider._(argument: userId, from: this);

  @override
  String toString() => r'groupsProvider';
}

/// 목록은 로컬 캐시로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
/// 끝까지 진행된다.

abstract class _$GroupsNotifier extends $StreamNotifier<List<Group>> {
  late final _$args = ref.$arg as String;
  String get userId => _$args;

  Stream<List<Group>> build(String userId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<List<Group>>, List<Group>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<List<Group>>, List<Group>>,
              AsyncValue<List<Group>>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}

/// 이 실행에서의 마지막 갱신 상태.

@ProviderFor(groupRefresh)
final groupRefreshProvider = GroupRefreshFamily._();

/// 이 실행에서의 마지막 갱신 상태.

final class GroupRefreshProvider
    extends
        $FunctionalProvider<
          AsyncValue<GroupRefresh>,
          GroupRefresh,
          Stream<GroupRefresh>
        >
    with $FutureModifier<GroupRefresh>, $StreamProvider<GroupRefresh> {
  /// 이 실행에서의 마지막 갱신 상태.
  GroupRefreshProvider._({
    required GroupRefreshFamily super.from,
    required String super.argument,
  }) : super(
         retry: noRetry,
         name: r'groupRefreshProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$groupRefreshHash();

  @override
  String toString() {
    return r'groupRefreshProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<GroupRefresh> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<GroupRefresh> create(Ref ref) {
    final argument = this.argument as String;
    return groupRefresh(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is GroupRefreshProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$groupRefreshHash() => r'f6c3e09a1e40e4cabbe3bd235dba2be34167243d';

/// 이 실행에서의 마지막 갱신 상태.

final class GroupRefreshFamily extends $Family
    with $FunctionalFamilyOverride<Stream<GroupRefresh>, String> {
  GroupRefreshFamily._()
    : super(
        retry: noRetry,
        name: r'groupRefreshProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 이 실행에서의 마지막 갱신 상태.

  GroupRefreshProvider call(String userId) =>
      GroupRefreshProvider._(argument: userId, from: this);

  @override
  String toString() => r'groupRefreshProvider';
}

/// 서버에는 반영됐지만 아직 목록에 보이지 않는 변경이 있는지.

@ProviderFor(UnseenGroupChange)
final unseenGroupChangeProvider = UnseenGroupChangeFamily._();

/// 서버에는 반영됐지만 아직 목록에 보이지 않는 변경이 있는지.
final class UnseenGroupChangeProvider
    extends $NotifierProvider<UnseenGroupChange, bool> {
  /// 서버에는 반영됐지만 아직 목록에 보이지 않는 변경이 있는지.
  UnseenGroupChangeProvider._({
    required UnseenGroupChangeFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'unseenGroupChangeProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$unseenGroupChangeHash();

  @override
  String toString() {
    return r'unseenGroupChangeProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  UnseenGroupChange create() => UnseenGroupChange();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is UnseenGroupChangeProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$unseenGroupChangeHash() => r'ec61c4097db3451eb1b959eeb076b863dc498b43';

/// 서버에는 반영됐지만 아직 목록에 보이지 않는 변경이 있는지.

final class UnseenGroupChangeFamily extends $Family
    with $ClassFamilyOverride<UnseenGroupChange, bool, bool, bool, String> {
  UnseenGroupChangeFamily._()
    : super(
        retry: null,
        name: r'unseenGroupChangeProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 서버에는 반영됐지만 아직 목록에 보이지 않는 변경이 있는지.

  UnseenGroupChangeProvider call(String userId) =>
      UnseenGroupChangeProvider._(argument: userId, from: this);

  @override
  String toString() => r'unseenGroupChangeProvider';
}

/// 서버에는 반영됐지만 아직 목록에 보이지 않는 변경이 있는지.

abstract class _$UnseenGroupChange extends $Notifier<bool> {
  late final _$args = ref.$arg as String;
  String get userId => _$args;

  bool build(String userId);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
