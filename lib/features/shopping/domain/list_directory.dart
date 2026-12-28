import 'package:freezed_annotation/freezed_annotation.dart';

part 'list_directory.freezed.dart';

/// 장보기 목록 하나를 가리킨다.
@freezed
sealed class ShoppingListRef with _$ShoppingListRef {
  /// 이 휴대폰에만 있는 목록.
  const factory device() = DeviceList;

  const factory group(String groupId) = GroupList;
}

@freezed
abstract class ListMember with _$ListMember {
  const factory({required String userId, required String displayName}) =
      _ListMember;
}

/// 고를 수 있는 그룹 목록.
@freezed
abstract class GroupListOption with _$GroupListOption {
  const factory({
    required String groupId,
    required String name,

    /// 이름순.
    required List<ListMember> members,
  }) = _GroupListOption;

  const new _();

  /// 지금 구성원이 아니면 null.
  String? nameOf(String? userId) => members
      .where((member) => member.userId == userId)
      .firstOrNull
      ?.displayName;
}

@freezed
abstract class ShoppingLists with _$ShoppingLists {
  const factory({
    required ShoppingListRef current,

    /// 먼저 만들어진 순.
    @Default([]) List<GroupListOption> groups,

    /// 보던 그룹이 사라져 이 휴대폰 목록으로 바꿨다. 다시 고르면 풀린다.
    @Default(false) bool isLost,
  }) = _ShoppingLists;

  const new _();

  /// 이 휴대폰 목록을 보고 있으면 null.
  GroupListOption? get currentGroup => switch (current) {
    DeviceList() => null,
    GroupList(:final groupId) =>
      groups.where((group) => group.groupId == groupId).firstOrNull,
  };
}

/// 어떤 목록이 있고 무엇을 보고 있는지. 선택은 화면의 일이며 권한과 무관하다.
abstract interface class ListDirectory {
  /// 고른 적이 없으면 가장 먼저 만들어진 그룹을 고른다. 보던 그룹이 사라지면
  /// 다른 그룹이 아니라 이 휴대폰 목록으로 바꾼다. 엉뚱한 그룹에 항목이 들어가지
  /// 않게 하기 위해서다.
  Stream<ShoppingLists> watch();

  Future<void> select(ShoppingListRef list);
}
