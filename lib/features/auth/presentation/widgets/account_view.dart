import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/features/auth/presentation/auth_notifier.dart';
import 'package:nest/features/auth/presentation/widgets/delete_account_dialog.dart';
import 'package:nest/features/auth/presentation/widgets/display_name_form.dart';

class AccountView extends ConsumerWidget {
  const new({required this.name, required this.email, super.key});

  final String name;
  final String email;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      children: [
        ListTile(
          key: const Key('account.name'),
          leading: const Icon(Icons.person_outline),
          title: Text(name),
          subtitle: Text(email),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => unawaited(_editName(context)),
        ),
        const Divider(),
        ListTile(
          key: const Key('account.signOut'),
          leading: const Icon(Icons.logout),
          title: const Text('로그아웃'),
          subtitle: const Text('이 기기의 장보기 목록은 남아요'),
          onTap: () => unawaited(ref.read(authProvider.notifier).signOut()),
        ),
        ListTile(
          key: const Key('account.delete'),
          leading: const Icon(Icons.delete_outline),
          iconColor: Theme.of(context).colorScheme.error,
          textColor: Theme.of(context).colorScheme.error,
          title: const Text('계정 삭제'),
          onTap: () => unawaited(_confirmDelete(context)),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context) => showDialog<void>(
    context: context,
    builder: (_) => const DeleteAccountDialog(),
  );

  Future<void> _editName(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: SizedBox(
        height: 260,
        child: DisplayNameForm(
          initialValue: name,
          onSaved: () => Navigator.of(sheetContext).pop(),
        ),
      ),
    ),
  );
}
