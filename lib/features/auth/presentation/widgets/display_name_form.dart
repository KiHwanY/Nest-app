import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nest/core/widgets/single_field_form.dart';
import 'package:nest/features/auth/domain/display_name.dart';
import 'package:nest/features/auth/presentation/auth_messages.dart';
import 'package:nest/features/auth/presentation/auth_notifier.dart';

class DisplayNameForm extends ConsumerWidget {
  const new({this.initialValue = '', this.onSaved, super.key});

  final String initialValue;
  final VoidCallback? onSaved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleFieldForm(
      key: const ValueKey('displayName'),
      fieldKey: const Key('auth.displayName'),
      submitKey: const Key('auth.submit'),
      label: '이름',
      submitLabel: '저장',
      initialValue: initialValue,
      maxLength: DisplayName.maxLength,
      autofillHints: const [AutofillHints.nickname],
      header: const Text('같은 그룹의 구성원에게 보이는 이름이에요.'),
      onSubmit: (value) async {
        final name = DisplayName.tryParse(value);
        if (name == null) return '이름을 1~20자로 입력해 주세요';
        final failure = await ref
            .read(authProvider.notifier)
            .saveDisplayName(name);
        if (failure == null) onSaved?.call();
        return failure?.message;
      },
    );
  }
}
