import 'dart:async';
import 'dart:developer' as developer;

import 'package:nest/features/groups/data/group_error_mapper.dart';
import 'package:nest/features/groups/domain/group_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 초대 코드를 확인하기 전에 시도를 기록해야 한다.
final class AttemptRequiredException implements Exception {
  const new();
}

/// 현재 로그인한 계정으로 서버 함수를 부르고 오류를 [GroupFailure] 로 바꾼다.
final class GroupRpc {
  const new(this._client, this._timeout);

  final SupabaseClient _client;
  final Duration _timeout;

  String? get userId => _client.auth.currentUser?.id;

  String requireUser() =>
      userId ?? (throw const GroupFailureException(GroupFailure.signedOut));

  /// [onlyAs] 를 주면 그 계정으로 로그인해 있을 때만 보낸다.
  Future<Object?> call(
    String name,
    Map<String, Object?> params, {
    String? onlyAs,
  }) async {
    final sender = requireUser();
    if (onlyAs != null && onlyAs != sender) {
      throw const GroupFailureException(GroupFailure.signedOut);
    }
    try {
      return await _client.rpc<Object?>(name, params: params).timeout(_timeout);
    } on PostgrestException catch (error) {
      if (error.message == 'attempt_required') {
        throw const AttemptRequiredException();
      }
      // 다른 기기에서 지운 계정이다. 그 사이에 바뀐 계정은 건드리지 않는다.
      if (error.message == 'not_authenticated' && userId == sender) {
        await _signOut();
      }
      throw toGroupFailure(error);
    } on Object catch (error) {
      throw toGroupFailure(error);
    }
  }

  Future<void> _signOut() async {
    try {
      await _client.auth.signOut().timeout(_timeout);
    } on Object catch (error) {
      developer.log('서버 로그아웃 실패: ${error.runtimeType}', name: 'groups');
    }
  }
}
