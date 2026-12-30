import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/features/ledger/data/ledger_tables.dart';

import '../support/backend.dart';
import '../support/device.dart';
import '../support/ledger.dart';
import '../support/sync_probe.dart';

/// 가계부가 없던 버전에서 쓰던 휴대폰을 업데이트해도 잃는 것이 없는지 확인한다.
void main() {
  test('이전 버전의 데이터와 보내지 못한 변경이 남고, 먼저 받은 지출이 보인다', () async {
    const added = [ledgerEntriesSpec, formerMembersSpec, currentLedgersSpec];
    final device = await Device.open(
      tables: [
        for (final table in appTableSpecs)
          if (!added.contains(table)) table,
      ],
    );
    for (final name in ['우유', '계란', '빵']) {
      await device.database.customStatement(
        'INSERT INTO local_shopping_items (id, name, updated_at) '
        "VALUES (uuid(), ?, '2026-01-01T00:00:00.000Z')",
        [name],
      );
    }
    await device.signIn('엄마');
    final groupId = await createGroup(device.user);
    await device.waitForGroup(groupId);
    for (final name in ['쌀', '두부', '파']) {
      await device.add(groupId, name);
    }
    // 새 버전을 쓰는 구성원이 먼저 지출을 적었다.
    final reply = await changeLedger(
      device.user,
      'put',
      newUuid(),
      expenseData(groupId, device.user),
    );
    expect(reply.isOk, isTrue);
    await device.waitForUpload();
    await pullUntil(
      device.user.token,
      (rows) => rows['ledger_entries']?.length == 1,
    );
    await device.waitUntil(
      () async =>
          (await device.database
                  .customSelect(
                    'SELECT count(*) AS n FROM ps_untyped '
                    "WHERE type = 'ledger_entries'",
                  )
                  .getSingle())
              .read<int>('n') ==
          1,
    );
    device.isOnline = false;
    await device.add(groupId, '김');
    await device.add(groupId, '감자');
    final local = await device.rows('local_shopping_items');
    final shared = await device.rows('shopping_items');
    expect((local.length, shared.length), (3, 5));

    await device.restart();
    expect(await device.rows('local_shopping_items'), local);
    expect(await device.rows('shopping_items'), shared);
    expect(await device.engine.pendingRecords(), 2);
    expect(await device.count('ledger_entries'), 1);

    device.isOnline = true;
    await device.connect();
    await device.waitForUpload();
    final server = await pullUntil(
      device.user.token,
      (rows) => rows['shopping_items']?.length == 5,
    );
    expect(server['shopping_items'], hasLength(5));
    expect(await device.rows('local_shopping_items'), local);
    expect(await device.rejections(), isEmpty);
  });
}
