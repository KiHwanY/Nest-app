import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/core/widgets/member_avatar.dart';
import 'package:nest/core/widgets/pop_if_current.dart';
import 'package:nest/core/widgets/raised_card.dart';
import 'package:nest/core/widgets/scene_banner.dart';
import 'package:nest/core/widgets/single_field_form.dart';
import 'package:nest/core/widgets/sunburst.dart';
import 'package:nest/features/auth/presentation/widgets/delete_account_dialog.dart';
import 'package:nest/features/auth/presentation/widgets/display_name_form.dart';
import 'package:nest/features/auth/presentation/widgets/sign_out_flow.dart';

class AccountView extends StatelessWidget {
  const new({
    required this.userId,
    required this.name,
    required this.email,
    super.key,
  });

  final String userId;
  final String name;
  final String email;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return ListView(
      children: [
        SceneBanner(
          size: const Size(320, 150),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [NestColors.dawn, Color(0xFFFFE08A)],
              ),
            ),
            child: CustomPaint(
              painter: const SunburstPainter(color: Color(0x40FFF3B8)),
              child: Align(
                alignment: const Alignment(0, -.35),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: MemberAvatar(userId: userId, name: name, size: 92),
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            children: [
              RaisedCard(
                child: ListTile(
                  key: const Key('account.name'),
                  leading: const Icon(Icons.badge, color: NestColors.tomato),
                  title: Text(name),
                  subtitle: Text(email),
                  trailing: const Icon(Icons.edit),
                  onTap: () => unawaited(_editName(context)),
                ),
              ),
              SignOutAction(
                builder: (_, onSignOut) => RaisedCard(
                  child: ListTile(
                    key: const Key('account.signOut'),
                    leading: const Icon(Icons.logout, color: NestColors.leaf),
                    title: const Text('로그아웃'),
                    subtitle: Text(
                      onSignOut == null
                          ? '로그아웃하는 중이에요…'
                          : "'이 휴대폰' 장보기 목록은 남아요",
                    ),
                    onTap: onSignOut,
                  ),
                ),
              ),
              RaisedCard(
                child: ListTile(
                  key: const Key('account.delete'),
                  leading: const Icon(Icons.delete_outline),
                  iconColor: error,
                  textColor: error,
                  title: Text('계정 삭제', style: TextStyle(color: error)),
                  onTap: () => unawaited(_confirmDelete(context)),
                ),
              ),
            ],
          ),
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
