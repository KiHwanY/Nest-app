import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/core/widgets/nest_art.dart';
import 'package:nest/core/widgets/raised_card.dart';
import 'package:nest/features/shopping/domain/list_directory.dart';
import 'package:nest/features/shopping/presentation/device_import_notifier.dart';
import 'package:nest/features/shopping/presentation/shopping_lists_notifier.dart';
import 'package:nest/features/shopping/presentation/widgets/import_card.dart';

const _deviceListName = '이 휴대폰';

/// 가게 간판의 이름. 누르면 볼 목록을 고른다.
class ListSwitcher extends ConsumerWidget {
  const new({required this.lists, super.key});

  final ShoppingLists lists;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = lists.currentGroup?.name ?? _deviceListName;
    return Semantics(
      button: true,
      label: '보고 있는 목록 $name, 바꾸기',
      excludeSemantics: true,
      onTap: () => unawaited(_open(context, ref)),
      child: InkWell(
        key: const Key('shopping.listSwitcher'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => unawaited(_open(context, ref)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: Text(name, overflow: TextOverflow.ellipsis)),
              const Icon(Icons.arrow_drop_down),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        // 시트가 닫힌 뒤에도 쓸 수 있도록 간판의 context 를 쓴다.
        builder: (_) => _ListSheet(
          onImport: (groupId) =>
              unawaited(importDeviceList(context, ref, groupId)),
        ),
      );
}

/// 열어 둔 사이에 그룹이 바뀌어도 따라간다.
class _ListSheet extends ConsumerWidget {
  const new({required this.onImport});

  final void Function(String groupId) onImport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(shoppingListsProvider).value;
    Widget tile(ShoppingListRef list, String key, String name, String detail) {
      final isCurrent = lists?.current == list;
      return RaisedCard(
        color: isCurrent ? NestColors.leafPale : Colors.white,
        child: ListTile(
          key: Key('shopping.list.$key'),
          selected: isCurrent,
          leading: NestArt(
            list is DeviceList ? 'items/basket' : 'faces/bird',
            width: 40,
          ),
          title: Text(name),
          subtitle: Text(detail),
          trailing: isCurrent ? const Icon(Icons.check) : null,
          onTap: () {
            unawaited(ref.read(shoppingListsProvider.notifier).select(list));
            Navigator.of(context).pop();
          },
        ),
      );
    }

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            '어느 가게로 갈까요?',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        for (final group in lists?.groups ?? const <GroupListOption>[])
          tile(
            GroupList(group.groupId),
            group.groupId,
            group.name,
            '구성원 ${group.members.length}명과 함께 써요',
          ),
        tile(const DeviceList(), 'device', _deviceListName, '나만 볼 수 있어요'),
        if (lists?.currentGroup case final group?)
          if (ref.watch(deviceImportProvider(group.groupId)).value
              case final count? when count > 0) ...[
            const Divider(),
            ListTile(
              key: const Key('shopping.list.import'),
              leading: const Icon(Icons.playlist_add),
              title: Text("이 휴대폰의 물건 $count개를 '${group.name}'에 추가"),
              onTap: () {
                Navigator.of(context).pop();
                onImport(group.groupId);
              },
            ),
          ],
      ],
    );
  }
}

/// 보던 그룹이 사라져 목록이 바뀐 것을 알린다. 확인할 때까지 남는다.
class LostListNotice extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => RaisedCard(
    color: NestColors.sign,
    margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: const Text('보던 그룹을 더 볼 수 없어 이 휴대폰 목록으로 바꿨어요'),
            ),
          ),
          TextButton(
            key: const Key('shopping.lost.dismiss'),
            onPressed: () => unawaited(
              ref
                  .read(shoppingListsProvider.notifier)
                  .select(const DeviceList()),
            ),
            child: const Text('확인'),
          ),
        ],
      ),
    ),
  );
}
