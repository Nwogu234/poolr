import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../auth/admin_auth_repository.dart';
import 'admin_ui.dart';

/// "Confirm it's you": the fresh email-code step before a sensitive admin
/// change (C5, approved by the product owner as a reuse of the O3 email-code screen).
/// Not on the admin boards. Sends a fresh code to [email] and returns true
/// only once the auth repository accepts the code (a fresh session is then
/// in place, so REAUTH_REQUIRED actions go through).
Future<bool> confirmItsYou(BuildContext context, {required String email}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => _ConfirmItsYouDialog(email: email),
  );
  return ok ?? false;
}

class _ConfirmItsYouDialog extends ConsumerStatefulWidget {
  const _ConfirmItsYouDialog({required this.email});

  final String email;

  @override
  ConsumerState<_ConfirmItsYouDialog> createState() => _ConfirmItsYouDialogState();
}

class _ConfirmItsYouDialogState extends ConsumerState<_ConfirmItsYouDialog> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(adminAuthRepositoryProvider).sendReauthCode();
  }

  Future<void> _confirm() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final bool ok;
    try {
      ok = await ref.read(adminAuthRepositoryProvider).verifyReauthCode(_code.text);
    } on Object {
      // The staff session could not be renewed: they are signed out and the
      // portal goes back to the sign-in page.
      if (mounted) Navigator.of(context).pop(false);
      return;
    }
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = "That code didn't work. Check it and try again.";
      });
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: PoolrColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Text("Confirm it's you", style: AdminText.h2.copyWith(fontSize: 22))),
              const SizedBox(height: 8),
              Text(
                "We've sent a code to ${widget.email} to confirm this change.",
                style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _code,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                onChanged: (_) => setState(() {}),
                style: PoolrType.priceLg.copyWith(letterSpacing: 8),
                textAlign: TextAlign.center,
                decoration: const InputDecoration(labelText: '6-digit code'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: PoolrType.bodySm.copyWith(color: PoolrColors.red)),
              ],
              const SizedBox(height: 16),
              AdminPrimaryButton(label: 'Confirm', onPressed: _code.text.length == 6 && !_busy ? _confirm : null),
              const SizedBox(height: 4),
              TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
            ],
          ),
        ),
      ),
    );
  }
}
