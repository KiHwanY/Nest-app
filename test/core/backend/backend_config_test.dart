import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/backend/backend_config.dart';

void main() {
  test('주소와 키가 모두 있어야 설정이 된다', () {
    BackendConfig? parse(String url, String key) =>
        BackendConfig.parse(url: url, publishableKey: key);

    expect(parse('', ''), isNull);
    expect(parse('https://a.example', ''), isNull);
    expect(parse('', 'sb_publishable_x'), isNull);
    expect(parse('https://a.example', 'sb_publishable_x'), isNotNull);
  });

  test('secret key 를 넣으면 실행을 막는다', () {
    expect(
      () => BackendConfig.parse(
        url: 'https://a.example',
        publishableKey:
            'sb_secret_'
            'x',
      ),
      throwsArgumentError,
    );
  });
}
