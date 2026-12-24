import 'package:drift/drift.dart';
import 'package:nest/core/db/app_database.dart';
import 'package:nest/core/no_retry.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/sync/reread_stream.dart';
import 'package:nest/sync/sync_engine.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'drift_list_directory.g.dart';

/// 로그인을 기다리지 않고 동기화 데이터의 주인을 기준으로 보인다. 오프라인으로
/// 앱을 켜도 그룹 목록이 바로 나온다.
final class DriftListDirectory implements ListDirectory {
  const new(this._database);

  final AppDatabase _database;

  @override
  Stream<ShoppingLists> watch() => rereadOn(
    [
      _database.tableUpdates(
        TableUpdateQuery.onAllTables([
          _database.syncedGroups,
          _database.syncedGroupMembers,
          _database.syncedProfiles,
          _database.currentLists,
        ]),
      ),
      _database.sync.watchState().map(_ownerOf).distinct(),
    ],
    _read,
    isSame: (a, b) => a == b,
    isClosed: () => false,
  );

  /// 숨겨 둔 데이터의 주인은 없는 것으로 본다.
  static ({String accountId, bool hasSynced})? _ownerOf(SyncState state) =>
      switch (state.ownerId) {
        final id? when !state.isSuspended => (
          accountId: id,
          hasSynced: state.hasSynced,
        ),
        _ => null,
      };

  Future<ShoppingLists> _read() async {
    // 그룹을 먼저 읽는다. 엔진은 비우기 전에 주인을 숨기므로, 비우는 중에 읽은
    // 빈 목록을 "그룹이 사라졌다" 로 착각하지 않는다.
    final everyGroup = await _readGroups();
    final owner = _ownerOf(await _database.sync.watchState().first);
    if (owner == null) return const ShoppingLists(current: DeviceList());
    final accountId = owner.accountId;
    final groups = _groupsOf(accountId, everyGroup);
    final choice = await _readChoice(accountId);
    ShoppingLists showing(ShoppingListRef list, {bool isLost = false}) =>
        ShoppingLists(current: list, groups: groups, isLost: isLost);

    if (choice == null) {
      if (groups.isEmpty) return showing(const DeviceList());
      // 저장해 두어야 이 그룹이 사라졌을 때 다음 그룹으로 넘어가지 않는다.
      final first = groups.first.groupId;
      final isWritten = await _write(accountId, first, replacing: choice);
      if (!isWritten) return await _read();
      return showing(GroupList(first));
    }
    final groupId = choice.groupId;
    if (groupId == null) {
      return showing(const DeviceList(), isLost: choice.isLost);
    }
    if (groups.any((group) => group.groupId == groupId)) {
      return showing(GroupList(groupId));
    }
    if (!owner.hasSynced) return showing(const DeviceList());
    final isWritten = await _write(accountId, null, replacing: choice);
    if (!isWritten) return await _read();
    return showing(const DeviceList(), isLost: true);
  }

  Future<List<GroupListOption>> _readGroups() async {
    final groups = _database.syncedGroups;
    final members = _database.syncedGroupMembers;
    final profiles = _database.syncedProfiles;
    final query =
        _database.select(groups).join([
            innerJoin(members, members.groupId.equalsExp(groups.id)),
            innerJoin(profiles, profiles.id.equalsExp(members.userId)),
          ])
          ..where(groups.name.isNotNull() & profiles.displayName.isNotNull())
          // id 는 만든 시각 순이다.
          ..orderBy([
            OrderingTerm.asc(groups.id),
            OrderingTerm.asc(profiles.displayName),
            OrderingTerm.asc(profiles.id),
          ]);
    final byId = <String, GroupListOption>{};
    for (final row in await query.get()) {
      final group = row.readTable(groups);
      final profile = row.readTable(profiles);
      final option = byId[group.id];
      byId[group.id] = GroupListOption(
        groupId: group.id,
        name: group.name,
        members: [
          ...?option?.members,
          ListMember(userId: profile.id, displayName: profile.displayName),
        ],
      );
    }
    return byId.values.toList();
  }

  Future<CurrentListRow?> _readChoice(String accountId) => (_database.select(
    _database.currentLists,
  )..where((t) => t.id.equals(accountId))).getSingleOrNull();

  @override
  Future<void> select(ShoppingListRef list) async {
    final owner = _ownerOf(await _database.sync.watchState().first);
    if (owner == null) return;
    final groupId = switch (list) {
      DeviceList() => null,
      GroupList(:final groupId) => groupId,
    };
    await _database.transaction(
      () => _replace(owner.accountId, groupId, isLost: false),
    );
  }

  /// 자동으로 고른 것을 저장한다. 읽은 뒤에 사용자가 직접 골랐거나, 그룹이
  /// 도착했거나, 데이터가 숨겨졌으면 저장하지 않고 false 를 돌려준다.
  Future<bool> _write(
    String accountId,
    String? groupId, {
    required CurrentListRow? replacing,
  }) => _database.transaction(() async {
    if (await _readChoice(accountId) != replacing) return false;
    // 비우기 전에 숨기므로 그룹을 먼저, 주인을 나중에 본다.
    final groups = _groupsOf(accountId, await _readGroups());
    final owner = _ownerOf(await _database.sync.watchState().first);
    if (owner?.accountId != accountId) return false;
    final isLost = groupId == null;
    final expected = groupId ?? replacing?.groupId;
    final exists = groups.any((group) => group.groupId == expected);
    if (exists == isLost) return false;
    await _replace(accountId, groupId, isLost: isLost);
    return true;
  });

  static List<GroupListOption> _groupsOf(
    String accountId,
    List<GroupListOption> groups,
  ) => [
    for (final group in groups)
      if (group.members.any((m) => m.userId == accountId)) group,
  ];

  Future<void> _replace(
    String accountId,
    String? groupId, {
    required bool isLost,
  }) async {
    await _database.delete(_database.currentLists).go();
    await _database
        .into(_database.currentLists)
        .insert(
          CurrentListsCompanion.insert(
            id: accountId,
            groupId: Value(groupId),
            isLost: isLost,
          ),
        );
  }
}

@Riverpod(keepAlive: true, retry: noRetry)
Future<ListDirectory> listDirectory(Ref ref) async =>
    DriftListDirectory(await ref.watch(appDatabaseProvider.future));
