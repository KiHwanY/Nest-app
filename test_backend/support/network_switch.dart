import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

/// 기기 하나와 동기화 서비스 사이의 중계기. 끊으면 이어져 있던 연결도 끊긴다.
final class NetworkSwitch {
  new _(this._server, this._target) {
    _server.listen(_relay);
  }

  static Future<NetworkSwitch> to(Uri target) async => NetworkSwitch._(
    await ServerSocket.bind(InternetAddress.loopbackIPv4, 0),
    target,
  );

  final ServerSocket _server;
  final Uri _target;
  final Set<Socket> _sockets = {};
  bool _isOn = true;

  Uri get url => _target.replace(host: '127.0.0.1', port: _server.port);

  bool get isOn => _isOn;
  set isOn(bool value) {
    _isOn = value;
    if (!value) _destroyAll();
  }

  Future<void> _relay(Socket client) async {
    if (!_isOn) return client.destroy();
    final Socket upstream;
    try {
      upstream = await Socket.connect(_target.host, _target.port);
    } on SocketException {
      return client.destroy();
    }
    _sockets.addAll([client, upstream]);
    if (!_isOn) return _destroyAll();
    void pipe(Socket from, Socket to) => from.listen(
      to.add,
      onError: (Object _) => to.destroy(),
      onDone: to.destroy,
      cancelOnError: true,
    );
    // 끊긴 소켓에 쓰면 done 이 오류로 끝난다. 끊는 것이 목적이므로 무시한다.
    for (final socket in [client, upstream]) {
      unawaited(socket.done.then<void>((_) {}, onError: (_) {}));
    }
    pipe(client, upstream);
    pipe(upstream, client);
  }

  void _destroyAll() {
    for (final socket in _sockets.toList()) {
      socket.destroy();
    }
    _sockets.clear();
  }

  Future<void> close() async {
    isOn = false;
    await _server.close();
  }
}

/// Supabase 요청을 끊거나, 서버가 처리한 뒤 응답만 잃어버리는 클라이언트.
final class LossyClient extends http.BaseClient {
  final http.Client _inner = http.Client();
  bool isOn = true;
  int repliesToLose = 0;

  /// 이 이름의 요청 하나의 응답을 잃는다.
  String? loseReplyOf;

  /// 서버에 함수를 배포하지 않은 상태를 흉내 낸다.
  bool isFunctionMissing = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!isOn) throw const SocketException('오프라인');
    final response = await _inner.send(
      isFunctionMissing && request.url.path.contains('/rpc/')
          ? _toMissingFunction(request as http.Request)
          : request,
    );
    final isNamed = request.url.pathSegments.last == loseReplyOf;
    if (isNamed || (repliesToLose > 0 && request.url.path.contains('/rpc/'))) {
      isNamed ? loseReplyOf = null : repliesToLose--;
      await response.stream.drain<void>();
      throw const SocketException('응답을 받지 못함');
    }
    return response;
  }

  http.Request _toMissingFunction(http.Request request) =>
      http.Request(request.method, Uri.parse('${request.url}_missing'))
        ..headers.addAll(request.headers)
        ..bodyBytes = request.bodyBytes;

  @override
  void close() => _inner.close();
}
