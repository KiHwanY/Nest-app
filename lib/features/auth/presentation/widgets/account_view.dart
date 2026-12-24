import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/pop_if_current.dart';
import 'package:nest/core/widgets/single_field_form.dart';
import 'package:nest/features/auth/presentation/widgets/delete_account_dialog.dart';
import 'package:nest/features/auth/presentation/widgets/display_name_form.dart';
import 'package:nest/features/auth/presentation/widgets/sign_out_flow.dart';

class AccountView extends StatelessWidget {
  const new({required this.name, required this.email, super.key});

  final String name;
  final String email;

  @override
  Widget build(BuildContext context) {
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
        SignOutAction(
          builder: (_, onSignOut) => ListTile(
            key: const Key('account.signOut'),
            leading: const Icon(Icons.logout),
            title: const Text('로그아웃'),
            subtitle: Text(
              onSignOut == null ? '로그아웃하는 중이에요…' : "'이 휴대폰' 장보기 목록은 남아요",
            ),
            onTap: onSignOut,
          ),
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

  Future<void> _editName(BuildContext context) => showFormSheet<void>(
    context,
    (sheetContext) => DisplayNameForm(
      initialValue: name,
      onSaved: () => popIfCurrent<void>(sheetContext),
    ),
  );
}
