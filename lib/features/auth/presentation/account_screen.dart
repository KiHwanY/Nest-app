import 'package:material_ui/material_ui.dart';
import 'package:nest/core/theme/nest_colors.dart';
import 'package:nest/features/auth/presentation/widgets/account_view.dart';
import 'package:nest/features/auth/presentation/widgets/signed_in_gate.dart';

class AccountScreen extends StatelessWidget {
  const new({super.key});

  static const _title = '계정';

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: const Key('account.screen'),
      child: SignedInGate(
        title: _title,
        builder: (context, user, name) => Scaffold(
          appBar: AppBar(
            title: const Text(_title),
            backgroundColor: NestColors.dawn,
            foregroundColor: NestColors.onDawn,
          ),
          body: SafeArea(
            child: AccountView(
              userId: user.userId,
              name: name,
              email: user.email,
            ),
          ),
        ),
      ),
    );
  }
}
