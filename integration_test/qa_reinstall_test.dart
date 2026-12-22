import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/account_app.dart';
import 'support/pump_until.dart';

const _phase = String.fromEnvironment('QA_PHASE');
const _storage = FlutterSecureStorage(
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  ),
);

/// 2단계 AC18 의 재설치 검사. 같은 시뮬레이터에서 `--dart-define=QA_PHASE=seed`
/// 로 로그인해 두고, 앱이 제거된 뒤 `QA_PHASE=check` 로 다시 실행한다.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('재설치하면 Keychain 에 남은 세션을 쓰지 않는다', (tester) async {
    final directory = Directory.systemTemp.createTempSync('nest_qa_reinstall');
    addTearDown(() => directory.deleteSync(recursive: true));
    final before = (await _storage.readAll()).keys
        .where((key) => key.startsWith('session.'))
        .toSet();
    debugPrint('QA $_phase: 시작 전 Keychain 세션 ${before.length}개');

    final app = await tester.openApp(directory);
    await tester.tap(byName('shopping.openAccount'));
    if (_phase == 'seed') {
      await tester.signInThroughUi();
      expect(await _storage.readAll(), isNotEmpty);
    } else {
      // 앱을 지워도 항목이 남았어야 이 검사가 의미가 있다.
      expect(before, isNotEmpty);
      await tester.pumpUntilFound(byName('auth.email'));
      final after = (await _storage.readAll()).keys.toSet();
      expect(after.intersection(before), isEmpty);
    }
    await tester.closeApp(app);
  }, skip: _phase.isEmpty);
}
