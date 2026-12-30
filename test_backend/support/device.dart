import 'package:flutter_test/flutter_test.dart';
import 'package:nest/core/backend/supabase_sync_backend.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/ids/id_generator.dart';
import 'package:nest/core/time/clock.dart';
import 'package:nest/features/ledger/data/drift_ledger_repository.dart';
import 'package:nest/features/shopping/data/drift_group_shopping_repository.dart';
import 'package:nest/features/shopping/domain/shopping_item.dart';
import 'package:nest/features/shopping/domain/shopping_item_input.dart';
import 'package:nest/sync/local_table_spec.dart';
import 'package:nest/sync/sync_backend.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../test/support/test_database.dart';
import 'backend.dart';
import 'network_switch.dart';
import 'sync_probe.dart';

/// 화면만 없는 휴대폰 한 대. 앱과 같은 DB·엔진·업로드 코드를 쓴다.
final class Device {
  new _(this._path, this._sync, this._clock);

  static Future<Device> open({
    Clock clock = const SystemClock(),
    List<LocalTableSpec> tables = appTableSpecs,
  }) async {
    final device = Device._(
      createTemporaryDatabasePath(),
      await NetworkSwitch.to(
        Uri.parse(const String.fromEnvironment('POWERSYNC_URL')),
      ),
      clock,
    );
    device.database = await openTestDatabase(device._path, tables: tables);
    addTearDown(device._close);
    return device;
  }

  final String _path;
  final NetworkSwitch _sync;
  final Clock _clock;
  final LossyClient http = LossyClient();
  late AppDatabase database;
  SupabaseClient? _client;
  TestUser? _user;

  TestUser get user => _user!;
  SupabaseClient get client => _client!;
  SyncEngine get engine => database.sync;

  /// 새 계정을 만들어 로그인하고 동기화를 켠다.
  Future<void> signIn(String name) async {
    final client = SupabaseClient(
      const String.fromEnvironment('SUPABASE_URL'),
      const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
      httpClient: http,
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    await _client?.dispose();
    _client = client;
    final email = newEmail();
    await client.auth.signInWithOtp(email: email);
    final reply = await client.auth.verifyOTP(
      email: email,
      token: (await readMail(email)).code,
      type: OtpType.email,
    );
    _user = TestUser(reply.user!.id, email, reply.session!.accessToken);
    await user.rpc('save_profile', {'name': name});
    await connect();
  }

  SyncBackend get backend =>
      SupabaseSyncBackend(_client!, endpoint: _sync.url, userId: user.id);

  Future<void> connect() => engine.connect(backend);

  bool get isOnline => _sync.isOn;
  set isOnline(bool value) {
    http.isOn = value;
    _sync.isOn = value;
  }

  /// 앱을 껐다가 다시 켠다. 이전 버전으로 열었던 DB 는 지금 버전으로 열린다.
  Future<void> restart() async {
    await database.close();
    database = await openTestDatabase(_path);
  }

  DriftGroupShoppingRepository list(String groupId) =>
      DriftGroupShoppingRepository(
        database,
        UuidV7IdGenerator(),
        _clock,
        groupId: groupId,
      );

  DriftLedgerRepository ledger(String groupId) => DriftLedgerRepository(
    database,
    UuidV7IdGenerator(),
    _clock,
    groupId: groupId,
  );

  Future<List<ShoppingItem>> items(String groupId) =>
      list(groupId).watchItems().first;

  /// 화면에 보이는 이름. 완료한 항목에는 `✓` 를 붙인다.
  Future<List<String>> names(String groupId) async => [
    for (final item in await items(groupId))
      [if (item.isChecked) '✓', item.name, ?item.quantity].join(' '),
  ];

  Future<String> add(String groupId, String name) =>
      list(groupId).add(ShoppingItemInput.parse(name: name));

  Future<List<Map<String, Object?>>> rows(String table) async => [
    for (final row in await database.customSelect('SELECT * FROM $table').get())
      row.data,
  ];

  Future<int> count(String table) async => (await rows(table)).length;

  Future<void> waitUntil(
    Future<bool> Function() isDone, {
    Duration within = const Duration(seconds: 10),
  }) async {
    final watch = Stopwatch()..start();
    while (!await isDone()) {
      if (watch.elapsed > within) {
        fail(
          '$within 안에 기대한 상태가 되지 않았다: '
          '${await engine.watchState().first}',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  Future<void> waitForGroup(String groupId) => waitUntil(
    () async => (await rows('groups')).any((row) => row['id'] == groupId),
  );

  Future<void> _close() async {
    await database.close();
    await _client?.dispose();
    http.close();
    await _sync.close();
  }
}

/// 소유자 A 와 구성원 B 의 휴대폰, 둘이 함께 쓰는 그룹.
Future<(Device, Device, String)> openPair({
  Clock clockA = const SystemClock(),
  Clock clockB = const SystemClock(),
}) async {
  final a = await Device.open(clock: clockA);
  final b = await Device.open(clock: clockB);
  await a.signIn('엄마');
  await b.signIn('아빠');
  final groupId = await createGroup(a.user);
  await join(b.user, await inviteCode(a.user, groupId));
  await a.waitForGroup(groupId);
  await b.waitForGroup(groupId);
  return (a, b, groupId);
}

/// 큐가 비고 두 기기의 모든 행이 서버와 같아질 때까지 기다린다.
Future<void> converge(Device a, Device b, String groupId) async {
  const tables = ['shopping_items', 'ledger_entries', 'former_members'];
  final watch = Stopwatch()..start();
  while (true) {
    final rows = await pullAll(a.user.token);
    final server = [for (final table in tables) rows[table] ?? const {}];
    final states = [
      for (final device in [a, b])
        (
          await device.engine.pendingRecords(),
          [
            for (final table in tables)
              {
                for (final row in await device.rows(table))
                  row['id']! as String: row,
              },
          ],
        ),
    ];
    if (states.every(
      (state) =>
          state.$1 == 0 &&
          equals(server).matches(state.$2, <Object?, Object?>{}),
    )) {
      return;
    }
    if (watch.elapsed > const Duration(seconds: 10)) {
      fail('10초 안에 같아지지 않았다\n서버: $server\nA: ${states[0]}\nB: ${states[1]}');
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
