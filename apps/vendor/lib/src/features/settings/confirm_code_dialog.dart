import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

/// "Confirm it's you": a six-digit email code asked for before a team or
/// bank change, styled like the member app's email-code screen (O3).
///
/// Returns true once a full six-digit code is confirmed, null if closed.
Future<bool?> showConfirmCodeDialog(BuildContext context, {required String email}) {
  return showDialog<bool>(
    context: context,
    barrierColor: PoolrColors.navy.withValues(alpha: 0.4),
    builder: (_) => ConfirmCodeDialog(email: email),
  );
}

class ConfirmCodeDialog extends StatefulWidget {
  const ConfirmCodeDialog({super.key, required this.email});

  final String email;

  @override
  State<ConfirmCodeDialog> createState() => _ConfirmCodeDialogState();
}

class _ConfirmCodeDialogState extends State<ConfirmCodeDialog> {
  final _code = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _code.addListener(() => setState(() {}));
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _complete => RegExp(r'^\d{6}$').hasMatch(_code.text);

  void _confirm() {
    if (_complete) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final subStyle = PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.45);
    return Dialog(
      backgroundColor: PoolrColors.white,
      surfaceTintColor: PoolrColors.white,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PoolrRadius.card)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: PoolrIconButton(
                  icon: LucideIcons.x,
                  tooltip: 'Close',
                  muted: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text("Confirm it's you", style: PoolrType.title.copyWith(fontSize: 26, letterSpacing: 0)),
                    ),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(text: "We've sent a code to "),
                          TextSpan(
                            text: widget.email,
                            style: const TextStyle(fontWeight: FontWeight.w700, color: PoolrColors.navy),
                          ),
                          const TextSpan(text: ' to confirm this change.'),
                        ],
                      ),
                      style: subStyle,
                    ),
                    const SizedBox(height: 24),
                    _CodeBoxes(controller: _code, focusNode: _focus, onComplete: _confirm),
                    const SizedBox(height: 24),
                    PoolrButton(label: 'Confirm', onPressed: _complete ? _confirm : null),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Six boxes over one hidden text field, so paste and one-time-code
/// autofill both work (as in the member app).
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({required this.controller, required this.focusNode, required this.onComplete});

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    final text = controller.text;
    return Stack(
      children: [
        Row(
          children: [
            for (var i = 0; i < 6; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(PoolrRadius.md),
                    border: Border.all(
                      color: i == text.length && focusNode.hasFocus ? PoolrColors.blue : PoolrColors.field,
                      width: i == text.length && focusNode.hasFocus ? 1.5 : 1,
                    ),
                  ),
                  child: Text(i < text.length ? text[i] : '', style: PoolrType.priceLg),
                ),
              ),
            ],
          ],
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              decoration: const InputDecoration(labelText: '6-digit code'),
              onChanged: (v) {
                if (v.length == 6) onComplete();
              },
            ),
          ),
        ),
      ],
    );
  }
}
