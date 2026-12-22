import 'package:nest/features/groups/domain/group_repository.dart';

extension GroupFailureMessage on GroupFailure {
  String get message => switch (this) {
    GroupFailure.offline => '인터넷에 연결한 뒤 다시 시도해 주세요',
    GroupFailure.signedOut => '로그인이 풀렸어요. 다시 로그인해 주세요',
    GroupFailure.notAllowed => '권한이 없거나 그 사이에 그룹이 바뀌었어요',
    GroupFailure.ownerMustTransfer => '나가려면 먼저 소유권을 넘겨 주세요',
    GroupFailure.invalidInvite => '코드가 틀렸거나 만료됐어요',
    GroupFailure.rateLimited => '코드는 1시간에 10번까지 확인할 수 있어요. 나중에 다시 시도해 주세요',
    GroupFailure.groupFull => '그룹 인원이 가득 찼어요',
    GroupFailure.limitReached => '그룹은 10개까지 참여할 수 있어요',
    GroupFailure.unknown => '문제가 생겼어요. 잠시 후 다시 시도해 주세요',
  };
}
