import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:nest/features/groups/domain/invite_code.dart';

part 'group.freezed.dart';

enum GroupRole { owner, member }

@freezed
abstract class Group with _$Group {
  const factory({
    required String id,
    required String name,
    required GroupRole myRole,

    /// 소유자가 먼저, 나머지는 이름순.
    required List<GroupMember> members,
  }) = _Group;
}

@freezed
abstract class GroupMember with _$GroupMember {
  const factory({
    required String userId,
    required String displayName,
    required GroupRole role,
  }) = _GroupMember;
}

@freezed
abstract class Invite with _$Invite {
  const factory({
    required InviteCode code,
    required DateTime expiresAt,
    required int remainingUses,
  }) = _Invite;
}
