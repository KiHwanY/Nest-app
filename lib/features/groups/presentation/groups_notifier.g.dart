// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'groups_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 목록은 로컬 DB 로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
/// 끝까지 진행된다.

@ProviderFor(GroupsNotifier)
final groupsProvider = GroupsNotifierFamily._();

/// 목록은 로컬 DB 로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
/// 끝까지 진행된다.
final class GroupsNotifierProvider
    extends $StreamNotifierProvider<GroupsNotifier, List<Group>> {
  /// 목록은 로컬 DB 로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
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

String _$groupsNotifierHash() => r'061a9428b80c02c7dd4c581d6f3c262873ee803e';

/// 목록은 로컬 DB 로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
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

  /// 목록은 로컬 DB 로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
  /// 끝까지 진행된다.

  GroupsNotifierProvider call(String userId) =>
      GroupsNotifierProvider._(argument: userId, from: this);

  @override
  String toString() => r'groupsProvider';
}

/// 목록은 로컬 DB 로만 바뀐다. 명령은 저장소를 먼저 받아 두므로 화면이 닫혀도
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

@ProviderFor(groupSync)
final groupSyncProvider = GroupSyncFamily._();

final class GroupSyncProvider
    extends
        $FunctionalProvider<AsyncValue<GroupSync>, GroupSync, Stream<GroupSync>>
    with $FutureModifier<GroupSync>, $StreamProvider<GroupSync> {
  GroupSyncProvider._({
    required GroupSyncFamily super.from,
    required String super.argument,
  }) : super(
         retry: noRetry,
         name: r'groupSyncProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$groupSyncHash();

  @override
  String toString() {
    return r'groupSyncProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<GroupSync> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<GroupSync> create(Ref ref) {
    final argument = this.argument as String;
    return groupSync(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is GroupSyncProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$groupSyncHash() => r'878246d6a8f250dcaf267a915fe5d4da3e7a0d99';

final class GroupSyncFamily extends $Family
    with $FunctionalFamilyOverride<Stream<GroupSync>, String> {
  GroupSyncFamily._()
    : super(
        retry: noRetry,
        name: r'groupSyncProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  GroupSyncProvider call(String userId) =>
      GroupSyncProvider._(argument: userId, from: this);

  @override
  String toString() => r'groupSyncProvider';
}

@ProviderFor(_arrivedGroups)
final _arrivedGroupsProvider = _ArrivedGroupsFamily._();

final class _ArrivedGroupsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Group>>,
          List<Group>,
          Stream<List<Group>>
        >
    with $FutureModifier<List<Group>>, $StreamProvider<List<Group>> {
  _ArrivedGroupsProvider._({
    required _ArrivedGroupsFamily super.from,
    required String super.argument,
  }) : super(
         retry: noRetry,
         name: r'_arrivedGroupsProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$_arrivedGroupsHash();

  @override
  String toString() {
    return r'_arrivedGroupsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<Group>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<Group>> create(Ref ref) {
    final argument = this.argument as String;
    return _arrivedGroups(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is _ArrivedGroupsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$_arrivedGroupsHash() => r'c8dc0e1a5bebe7d55400d656639e06cfd5c599e3';

final class _ArrivedGroupsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<Group>>, String> {
  _ArrivedGroupsFamily._()
    : super(
        retry: noRetry,
        name: r'_arrivedGroupsProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  _ArrivedGroupsProvider call(String userId) =>
      _ArrivedGroupsProvider._(argument: userId, from: this);

  @override
  String toString() => r'_arrivedGroupsProvider';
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

String _$unseenGroupChangeHash() => r'ebe28535ae3953d094e321ab98255a4256f71c3f';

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
