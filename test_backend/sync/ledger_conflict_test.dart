import 'package:flutter_test/flutter_test.dart';
import 'package:nest/features/ledger/domain/ledger_date.dart';
import 'package:nest/features/ledger/domain/ledger_entry.dart';
import 'package:nest/features/ledger/domain/settlement.dart';

import '../support/device.dart';
import '../support/ledger.dart';
import '../support/sync_probe.dart';

/// 가계부의 충돌 규칙(docs/stages/stage-4.md 결정 5)을 기기 두 대로 확인한다.
void main() {
  test('오프라인에서 적고 앱을 껐다 켜도 연결되면 두 기기의 정산이 같다', () async {
    final (a, b, groupId) = await openPair();
    final [mom, dad] = [a.user.id, b.user.id];
    final both = {mom, dad};
    final edited = await a.spend(groupId, 10000, paidBy: mom, people: both);
    final renamed = await b.spend(groupId, 7000, paidBy: dad, people: both);
    final deleted = await a.spend(groupId, 500, paidBy: mom, people: {dad});
    await converge(a, b, groupId);

    a.isOnline = false;
    for (final amount in [3000, 1001, 25000]) {
      await a.spend(groupId, amount, paidBy: mom, people: both);
    }
    await a.revise(groupId, edited, amount: 12000);
    await a.revise(groupId, renamed, title: '치킨');
    await a.ledger(groupId).softDelete(deleted);
    await a
        .ledger(groupId)
        .recordTransfer(
          Transfer(from: dad, to: mom, amount: 4000),
          christmasEve,
        );
    final offline = await a.balances(groupId);
    // 엄마가 낸 41,001원의 절반에서 아빠가 낸 7,000원의 절반과 송금을 뺀다.
    expect(offline, {mom: 13000, dad: -13000});

    await a.restart();
    expect(await a.balances(groupId), offline);
    expect(await a.engine.pendingRecords(), 7);
    a.isOnline = true;
    await a.connect();
    await converge(a, b, groupId);
    expect(await a.balances(groupId), offline);
    expect(await a.suggestions(groupId), [
      Transfer(from: dad, to: mom, amount: 13000),
    ]);
    await expectSameSettlement(a, b, groupId);
    expect(await a.rejections(), isEmpty);
    // 서버가 정규화한 뒤에도 같은 값이라 다시 올라가는 것이 없다.
    expect((await b.entry(groupId, edited))!.shares, {mom: 6000, dad: 6000});
  });

  test('표의 규칙대로 풀리고 두 기기가 같아진다', () async {
    final (a, b, groupId) = await openPair();
    final both = {a.user.id, b.user.id};

    /// 같은 지출 '저녁' 10,000원을 각자 고치고 차례로 연결한다. 각 기기에서
    /// 거부된 이유도 돌려준다.
    Future<(LedgerEntry?, List<String> fromA, List<String> fromB)> resolve({
      required Future<void> Function(Device device, String id) byA,
      required Future<void> Function(Device device, String id) byB,
      required bool isAFirst,
    }) async {
      final id = await a.spend(
        groupId,
        10000,
        paidBy: a.user.id,
        people: both,
        title: '저녁',
      );
      await converge(a, b, groupId);
      a.isOnline = false;
      b.isOnline = false;
      await byA(a, id);
      await byB(b, id);
      for (final device in isAFirst ? [a, b] : [b, a]) {
        device.isOnline = true;
        await device.waitForUpload();
      }
      await converge(a, b, groupId);
      await expectSameSettlement(a, b, groupId);

      final result = await a.entry(groupId, id);
      expect(await b.entry(groupId, id), result);
      final reasons = <List<String>>[];
      for (final device in [a, b]) {
        final rejections = await device.rejections();
        reasons.add([for (final rejection in rejections) rejection.reason]);
        await device.engine.dismissRejections({id});
      }
      return (result, reasons[0], reasons[1]);
    }

    Future<void> Function(Device, String) revise({
      int? amount,
      String? title,
      String? on,
      Set<String>? people,
    }) =>
        (device, id) => device.revise(
          groupId,
          id,
          amount: amount,
          title: title,
          spentOn: on == null ? null : LedgerDate.tryParse(on),
          people: people,
        );
    Future<void> delete(Device device, String id) =>
        device.ledger(groupId).softDelete(id);

    for (final isAFirst in [true, false]) {
      T first<T>(T fromA, T fromB) => isAFirst ? fromA : fromB;
      T last<T>(T fromA, T fromB) => isAFirst ? fromB : fromA;
      final lateOnly = (
        first(<String>[], ['conflict']),
        last(<String>[], ['conflict']),
      );

      var (entry, fromA, fromB) = await resolve(
        isAFirst: isAFirst,
        byA: revise(title: '치킨'),
        byB: revise(on: '2026-12-01'),
      );
      expect((entry!.title, entry.spentOn.value), ('치킨', '2026-12-01'));
      expect([...fromA, ...fromB], isEmpty, reason: '다른 필드는 둘 다');

      (entry, fromA, fromB) = await resolve(
        isAFirst: isAFirst,
        byA: revise(title: '치킨'),
        byB: revise(title: '피자'),
      );
      expect(entry!.title, last('치킨', '피자'), reason: '내용은 나중에 닿은 값');
      expect([...fromA, ...fromB], isEmpty);

      (entry, fromA, fromB) = await resolve(
        isAFirst: isAFirst,
        byA: revise(amount: 12000),
        byB: revise(title: '피자'),
      );
      expect((entry!.amount, entry.title), (12000, '피자'), reason: '돈 대 내용');
      expect([...fromA, ...fromB], isEmpty);

      (entry, fromA, fromB) = await resolve(
        isAFirst: isAFirst,
        byA: revise(amount: 12000),
        byB: revise(amount: 15000),
      );
      expect(entry!.amount, first(12000, 15000), reason: '금액은 먼저 닿은 값');
      expect(fromA, lateOnly.$1);
      expect(fromB, lateOnly.$2);

      (entry, fromA, fromB) = await resolve(
        isAFirst: isAFirst,
        byA: revise(amount: 12000),
        byB: revise(people: {b.user.id}),
      );
      expect(
        entry!.shares,
        first({a.user.id: 6000, b.user.id: 6000}, {b.user.id: 10000}),
        reason: '금액과 나눌 사람도 한 묶음',
      );
      expect((fromA.length, fromB.length), first((0, 1), (1, 0)));

      (entry, fromA, fromB) = await resolve(
        isAFirst: isAFirst,
        byA: revise(amount: 12000, title: '치킨'),
        byB: revise(amount: 15000, title: '피자'),
      );
      expect(
        (entry!.amount, entry.title),
        first((12000, '치킨'), (15000, '피자')),
        reason: '충돌하면 저장 전체를 거부',
      );
      expect(fromA, lateOnly.$1);
      expect(fromB, lateOnly.$2);

      (entry, fromA, fromB) = await resolve(
        isAFirst: isAFirst,
        byA: delete,
        byB: revise(title: '피자'),
      );
      expect(entry, isNull, reason: '삭제 대 내용');
      expect([...fromA, ...fromB], isEmpty);

      (entry, fromA, fromB) = await resolve(
        isAFirst: isAFirst,
        byA: delete,
        byB: revise(amount: 15000),
      );
      expect(entry, isNull, reason: '삭제 대 금액');
      expect(fromA, isEmpty);
      // B 가 먼저 닿으면 반영된 뒤에 지워진다.
      expect(fromB, first(['deleted'], <String>[]));
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('두 번 고친 응답을 잃은 사이 다른 사람이 고친 금액을 덮지 않는다', () async {
    final (a, b, groupId) = await openPair();
    final both = {a.user.id, b.user.id};
    final id = await a.spend(groupId, 10000, paidBy: a.user.id, people: both);
    await converge(a, b, groupId);

    a.isOnline = false;
    await a.revise(groupId, id, amount: 11000);
    await a.revise(groupId, id, amount: 12000);
    a.http.repliesToLose = 1;
    a.http.isOn = true;
    // 서버는 처리했지만 응답은 오지 않았다. 다시 보내기 전에 끊는다.
    await a.connect();
    await a.waitUntil(() async => a.http.repliesToLose == 0);
    a.isOnline = false;
    expect(await a.engine.pendingRecords(), 1);

    await b.waitUntil(
      () async => (await b.entry(groupId, id))!.amount == 12000,
    );
    await b.revise(groupId, id, amount: 15000);
    await b.waitForUpload();
    a.isOnline = true;
    await converge(a, b, groupId);
    expect((await a.entry(groupId, id))!.amount, 15000);
    expect([...await a.rejections(), ...await b.rejections()], isEmpty);
    await expectSameSettlement(a, b, groupId);
  });

  test('실행 취소는 되살리고, 다시 보낸 추가는 되살리지 못한다', () async {
    final (a, b, groupId) = await openPair();
    a.isOnline = false;
    final id = await a.spend(
      groupId,
      10000,
      paidBy: a.user.id,
      people: {b.user.id},
    );
    a.http.repliesToLose = 1;
    a.http.isOn = true;
    await a.connect();
    await a.waitUntil(() async => a.http.repliesToLose == 0);
    a.isOnline = false;
    await b.waitUntil(() async => await b.entry(groupId, id) != null);
    await b.ledger(groupId).softDelete(id);
    await b.waitForUpload();

    a.isOnline = true;
    await converge(a, b, groupId);
    expect(await a.entry(groupId, id), isNull);
    expect(await a.balances(groupId), isEmpty);

    await b.ledger(groupId).restore(id);
    await converge(a, b, groupId);
    expect((await a.entry(groupId, id))!.amount, 10000);
    expect([...await a.rejections(), ...await b.rejections()], isEmpty);
    await expectSameSettlement(a, b, groupId);
  });

  test('적은 사람은 두 기기에서 같고 서버가 정한다', () async {
    final (a, b, groupId) = await openPair();
    final id = await b.spend(
      groupId,
      10000,
      paidBy: a.user.id,
      people: {b.user.id},
    );
    await converge(a, b, groupId);
    expect((await a.entry(groupId, id))!.createdBy, b.user.id);
    final row = (await pullAll(a.user.token))['ledger_entries']![id]!;
    expect(row['created_by'], b.user.id);
  });
}
