import 'dart:async';

import 'package:nest/features/auth/domain/auth_repository.dart';
import 'package:nest/features/auth/domain/auth_status.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/auth/domain/email_address.dart';

/// 메모리에서 도는 계정. [serverName] 은 서버에 저장된 이름이다.
final class FakeAuthRepository implements AuthRepository {
  new({this.status = const AuthStatus.signedOut(), this.serverName});

  static const code = '123456';
  static const signedIn = AuthStatus.signedIn(
    userId: 'a',
    email: 'mom@example.test',
  );

  AuthStatus status;
  String? serverName;
  String? _localName;
  final StreamController<void> _changes = StreamController.broadcast();

  /// null 이 아니면 모든 명령이 이 이유로 실패한다.
  AuthFailure? failure;

  /// null 이 아니면 명령이 이것을 기다린다.
  Completer<void>? gate;
  final List<String> calls = [];

  @override
  Stream<AuthStatus> watchStatus() => _watch(() => status);

  @override
  Stream<String?> watchDisplayName() => _watch(() => _localName);

  /// 구독하는 순간의 값부터 빠짐없이 알린다.
  Stream<T> _watch<T>(T Function() read) => Stream.multi((listener) {
    listener.add(read());
    final subscription = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = subscription.cancel;
  });

  @override
  Future<void> sendCode(EmailAddress email) => _run('sendCode');

  @override
  Future<void> verifyCode(EmailAddress email, String code) async {
    await _run('verifyCode');
    if (code != FakeAuthRepository.code) {
      throw const AuthFailureException(AuthFailure.invalidCode);
    }
    status = signedIn;
    _changes.add(null);
  }

  @override
  Future<void> refreshProfile() async {
    await _run('refreshProfile');
    _localName = serverName;
    _changes.add(null);
  }

  @override
  Future<void> saveDisplayName(DisplayName name) async {
    await _run('saveDisplayName');
    _localName = serverName = name.value;
    _changes.add(null);
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    _endSession();
  }

  @override
  Future<void> deleteAccount() async {
    await _run('deleteAccount');
    _endSession();
  }

  void expireSession() => _endSession(expired: true);

  void _endSession({bool expired = false}) {
    status = AuthStatus.signedOut(expired: expired);
    _localName = null;
    _changes.add(null);
  }

  Future<void> _run(String name) async {
    calls.add(name);
    await gate?.future;
    if (failure case final failure?) throw AuthFailureException(failure);
  }
}
