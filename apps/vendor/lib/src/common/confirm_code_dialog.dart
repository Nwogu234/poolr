import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'code_boxes.dart';

/// "Confirm it's you": a six-digit email code asked for before a team or
/// bank change, styled like the member app's email-code screen (O3).
///
/// Returns true once the code is confirmed, null if closed. [verify]
/// checks the code with the server and returns an error sentence, or null
/// when it was right; without it any six digits are accepted (sample data).
Future<bool?> showConfirmCodeDialog(
  BuildContext context, {
  required String email,
  Future<String?> Function(String code)? verify,
}) {
  return showDialog<bool>(
    context: context,
    barrierColor: PoolrColors.navy.withValues(alpha: 0.4),
    builder: (_) => ConfirmCodeDialog(email: email, verify: verify),
  );
}

class ConfirmCodeDialog extends StatefulWidget {
  const ConfirmCodeDialog({super.key, required this.email, this.verify});

  final String email;
  final Future<String?> Function(String code)? verify;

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

  String? _error;
  bool _busy = false;

  Future<void> _confirm() async {
    if (!_complete || _busy) return;
    final verify = widget.verify;
    if (verify == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await verify(_code.text);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = error;
      });
      _code.clear();
    }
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
                    CodeBoxes(controller: _code, focusNode: _focus, onComplete: _confirm),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(_error!, style: PoolrType.caption.copyWith(color: PoolrColors.red)),
                      ),
                    ],
                    const SizedBox(height: 24),
                    PoolrButton(label: 'Confirm', onPressed: _complete && !_busy ? _confirm : null),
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
