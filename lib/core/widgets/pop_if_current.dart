import 'package:material_ui/material_ui.dart';

/// 처리하는 사이에 사용자가 시트를 닫았으면 아무것도 하지 않는다. 그냥 닫으면
/// 그 아래 화면이 닫힌다.
void popIfCurrent<T>(BuildContext context, [T? result]) {
  if (!context.mounted) return;
  if (ModalRoute.of(context)?.isCurrent ?? false) {
    Navigator.of(context).pop(result);
  }
}
