import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/features/groups/data/group_rpc.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:nest/features/groups/domain/invite_code.dart';

typedef _Attempt = ({String userId, InviteCode code});

/// 초대 코드로 참여하는 요청의 순서를 정한다.
final class InviteJoiner {
  new(this._rpc, this._ids);

  final GroupRpc _rpc;
  final IdGenerator _ids;

  /// 서버에 기록했을 수 있는 마지막 코드.
  _Attempt? _attempt;

  void forget() => _attempt = null;

  /// 시도를 기록하는 요청과 코드를 확인하는 요청으로 나뉜다. 기록은 1시간에
  /// 10번뿐이므로, 같은 코드를 다시 보낼 때는 확인부터 한다.
  Future<String> join(InviteCode code) async {
    final userId = _rpc.requireUser();
    final attempt = (userId: userId, code: code);
    final memberId = _ids.newId();
    if (_attempt == attempt) {
      final groupId = await _accept(attempt, memberId);
      if (groupId != null) return groupId;
    }
    _attempt = attempt;
    if (await _rpc.call('register_invite_attempt', {
          'code': code.value,
        }, onlyAs: userId) !=
        true) {
      _attempt = null;
      throw const GroupFailureException(GroupFailure.rateLimited);
    }
    return await _accept(attempt, memberId) ??
        (throw const GroupFailureException(GroupFailure.unknown));
  }

  /// 기록이 없어 확인하지 못했으면 null.
  Future<String?> _accept(_Attempt attempt, String memberId) async {
    final Object? reply;
    try {
      reply = await _rpc.call('accept_invite', {
        'member_id': memberId,
        'code': attempt.code.value,
      }, onlyAs: attempt.userId);
    } on AttemptRequiredException {
      return null;
    } on GroupFailureException catch (error) {
      // 참여에는 사용자가 고칠 수 있는 권한 문제가 없다.
      if (error.failure != GroupFailure.notAllowed) rethrow;
      throw const GroupFailureException(GroupFailure.unknown);
    }
    switch (reply) {
      case {
        'status': 'joined' || 'already_member',
        'group_id': final String groupId,
      }:
        _attempt = null;
        return groupId;
      case {'status': final String status}:
        throw GroupFailureException(switch (status) {
          'invalid' => GroupFailure.invalidInvite,
          'group_full' => GroupFailure.groupFull,
          'limit_reached' => GroupFailure.limitReached,
          _ => GroupFailure.unknown,
        });
      default:
        throw const GroupFailureException(GroupFailure.unknown);
    }
  }
}
