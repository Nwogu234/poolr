import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/backend.dart';
import 'test_login_repository.dart';

/// Most characters the server keeps for a test login.
const testLoginMaxLength = 500;

/// "Add test login": one field, sent with `set_vendor_test_login` (owner
/// only). The value is never shown back. Returns true once saved.
Future<bool?> showTestLoginDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    barrierColor: PoolrColors.navy.withValues(alpha: 0.4),
    builder: (_) => const TestLoginDialog(),
  );
}

class TestLoginDialog extends ConsumerStatefulWidget {
  const TestLoginDialog({super.key});

  @override
  ConsumerState<TestLoginDialog> createState() => _TestLoginDialogState();
}

class _TestLoginDialogState extends ConsumerState<TestLoginDialog> {
  final _value = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _value.addListener(() => setState(() => _error = null));
  }

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  bool get _valid => _value.text.trim().isNotEmpty;

  Future<void> _save() async {
    final vendorId = ref.read(currentVendorProvider)?.vendorId;
    if (!_valid || _busy || vendorId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(testLoginRepositoryProvider).save(vendorId, _value.text.trim());
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on PoolrRpcException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _message(e);
      });
    }
  }

  /// Card or bank details are refused with INVALID_INPUT, and only then is
  /// the server's hint shown. Any other code gets a plain sentence, so raw
  /// server text never reaches the page.
  static String _message(PoolrRpcException e) {
    final hint = e.hint;
    if (e.code == 'INVALID_INPUT' && hint != null && hint.trim().isNotEmpty) return hint;
    return _plain(e.code);
  }

  static String _plain(String code) => switch (code) {
    'NOT_ALLOWED' => 'Only the owner can add the test login.',
    'RATE_LIMITED' => 'Too many tries for now. Please wait a little and try again.',
    _ => "We couldn't save the test login. Please try again.",
  };

  @override
  Widget build(BuildContext context) {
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
                    Text(
                      'Test login for our reviewer',
                      style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.ink),
                    ),
                    const SizedBox(height: PoolrSpace.xs),
                    TextField(
                      controller: _value,
                      minLines: 4,
                      maxLines: 6,
                      keyboardType: TextInputType.multiline,
                      // A password may be in here: no autocorrect, suggestions
                      // or keyboard learning.
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      smartDashesType: SmartDashesType.disabled,
                      smartQuotesType: SmartQuotesType.disabled,
                      inputFormatters: [LengthLimitingTextInputFormatter(testLoginMaxLength)],
                      style: PoolrType.bodyMd,
                      decoration: InputDecoration(
                        helperText: 'Never shown back to you. Deleted 30 days after vetting.',
                        helperMaxLines: 2,
                        errorText: _error,
                        errorMaxLines: 3,
                        semanticCounterText: '',
                      ),
                    ),
                    const SizedBox(height: 24),
                    PoolrButton(label: 'Save', onPressed: _valid && !_busy ? _save : null),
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
