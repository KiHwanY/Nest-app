import 'package:flutter_test/flutter_test.dart';

import '../support/backend.dart';
import '../support/device.dart';
import '../support/ledger.dart';

/// 그룹당 한도인 10,000행에서 걸리는 시간(docs/stages/stage-4.md AC20).
void main() {
  test('10,000행의 잔액 계산과 업로드가 충분히 빠르다', () async {
    final (a, b, groupId) = await openPair();
    final [mom, dad] = [a.user.id, b.user.id];
    Future<Reply> addMany(int count) => a.user.rpc('apply_ledger_changes', {
      'user_id': mom,
      'changes': [
        for (var i = 0; i < count; i++)
          {
            'op': 'put',
            'id': newUuid(),
            'data': expenseData(
              groupId,
              a.user,
              shares: {mom: 5001, dad: 4999},
              title: '장보기',
            ),
          },
      ],
    });
    for (var i = 0; i < 98; i++) {
      expect((await addMany(100)).isOk, isTrue);
    }
    final upload = Stopwatch()..start();
    final reply = await addMany(100);
    upload.stop();
    expect('$reply', isNot(contains('rejected')));
    await addMany(100);

    final download = Stopwatch()..start();
    await b.waitUntil(
      () async => await b.count('ledger_entries') == 10000,
      within: const Duration(seconds: 40),
    );
    download.stop();
    final balance = Stopwatch()..start();
    expect(await b.balances(groupId), {mom: 49990000, dad: -49990000});
    balance.stop();
    // 측정값을 CI 기록에 남긴다.
    // ignore: avoid_print
    print(
      '10,000행: 잔액 ${balance.elapsedMilliseconds}ms, '
      '9,800행에서 100건 업로드 ${upload.elapsedMilliseconds}ms, '
      '받기 ${download.elapsedMilliseconds}ms',
    );
    expect(balance.elapsed, lessThan(const Duration(milliseconds: 200)));
    expect(upload.elapsed, lessThan(const Duration(seconds: 3)));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
