import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/features/shopping/presentation/device_import_notifier.dart';

/// 이 휴대폰 목록을 그룹으로 복사할지 묻는다. 가져올 것이 없거나 접었으면 자리를
/// 차지하지 않는다.
class ImportCard extends ConsumerWidget {
  const new({required this.groupId, required this.groupName, super.key});

  final String groupId;
  final String groupName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(deviceImportProvider(groupId)).value ?? 0;
    // 접었는지 알기 전에는 보이지 않아 깜빡이지 않는다.
    final isDismissed = ref.watch(importDismissedProvider(groupId)).value;
    if (count == 0 || (isDismissed ?? true)) return const SizedBox.shrink();
    return Card(
      key: const Key('shopping.import'),
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("이 휴대폰의 물건 $count개를 '$groupName'에 추가할까요?"),
            Text(
              '구성원 모두에게 보여요. 이 휴대폰 목록은 그대로 남아요.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                children: [
                  TextButton(
                    key: const Key('shopping.import.dismiss'),
                    onPressed: () => unawaited(
                      ref
                          .read(deviceImportProvider(groupId).notifier)
                          .dismiss(),
                    ),
                    child: const Text('안 할래요'),
                  ),
                  TextButton(
                    key: const Key('shopping.import.confirm'),
                    onPressed: () =>
                        unawaited(importDeviceList(context, ref, groupId)),
                    child: const Text('추가'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 가져오고 결과를 알린다. 두 번 눌러도 두 번 들어가지 않는다.
Future<void> importDeviceList(
  BuildContext context,
  WidgetRef ref,
  String groupId,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final notifier = ref.read(deviceImportProvider(groupId).notifier);
  final added = await notifier.importAll();
  if (added == 0) return;
  // 떠 있는 '실행 취소' 를 치우지 않고 그 뒤에 보인다.
  messenger.showSnackBar(
    SnackBar(content: Text(added == null ? '추가하지 못했어요' : '$added개를 추가했어요')),
  );
}
