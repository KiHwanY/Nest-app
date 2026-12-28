import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// 입력칸 하나와 버튼 하나. 오류를 입력칸 아래에 보이고, 처리 중에는 두 번
/// 보내지 않는다.
class SingleFieldForm extends StatefulWidget {
  const new({
    required this.fieldKey,
    required this.submitKey,
    required this.label,
    required this.submitLabel,
    required this.onSubmit,
    this.header,
    this.scene,
    this.autofocus = true,
    this.initialValue = '',
    this.keyboardType,
    this.autofillHints,
    this.inputFormatters,
    this.maxLength,
    this.footerBuilder,
    this.textCapitalization = TextCapitalization.none,
    super.key,
  });

  final Key fieldKey;
  final Key submitKey;
  final String label;
  final String submitLabel;

  /// 실패하면 보여 줄 문장, 성공하면 null.
  final Future<String?> Function(String value) onSubmit;
  final Widget? header;

  /// 화면 폭을 채우는 그림. 키보드가 떠 자리가 좁으면 숨긴다.
  final Widget? scene;
  final bool autofocus;
  final String initialValue;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final Widget Function(TextEditingController controller)? footerBuilder;
  final TextCapitalization textCapitalization;

  @override
  State<SingleFieldForm> createState() => _SingleFieldFormState();
}

class _SingleFieldFormState extends State<SingleFieldForm> {
  static const _minHeightForScene = 560.0;

  late final _controller = TextEditingController(text: widget.initialValue);
  String? _errorText;
  bool _isBusy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isBusy) return;
    setState(() {
      _isBusy = true;
      _errorText = null;
    });
    String? error;
    try {
      error = await widget.onSubmit(_controller.text);
    } on Object {
      error = '문제가 생겼어요. 잠시 후 다시 시도해 주세요';
    }
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      _errorText = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scene = widget.scene;
    if (scene == null) return _form(null);
    return LayoutBuilder(
      builder: (context, constraints) =>
          _form(constraints.maxHeight >= _minHeightForScene ? scene : null),
    );
  }

  Widget _form(Widget? scene) => ListView(
    // 시트 안에서는 내용만큼만 차지한다.
    shrinkWrap: true,
    children: [
      // 그림이 사라져도 입력칸의 자리가 바뀌지 않아 글자와 초점이 남는다.
      scene ?? const SizedBox.shrink(),
      Padding(
        padding: EdgeInsets.fromLTRB(24, scene == null ? 24 : 12, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.header case final header?) ...[
              header,
              const SizedBox(height: 20),
            ],
            TextField(
              key: widget.fieldKey,
              controller: _controller,
              autofocus: widget.autofocus,
              autocorrect: false,
              keyboardType: widget.keyboardType,
              textCapitalization: widget.textCapitalization,
              autofillHints: widget.autofillHints,
              inputFormatters: widget.inputFormatters,
              maxLength: widget.maxLength,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: widget.label,
                errorText: _errorText,
                errorMaxLines: 3,
                counterText: '',
              ),
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
              // 키보드의 완료를 눌러도 실패하면 이어서 고칠 수 있게 닫지 않는다.
              onEditingComplete: _submit,
            ),
            const SizedBox(height: 24),
            FilledButton(
              key: widget.submitKey,
              onPressed: _isBusy ? null : _submit,
              child: Text(_isBusy ? '처리 중…' : widget.submitLabel),
            ),
            if (widget.footerBuilder case final builder?) builder(_controller),
          ],
        ),
      ),
    ],
  );
}

/// 키보드에 가리지 않는 입력 시트.
Future<T?> showFormSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: builder(sheetContext),
      ),
    );
