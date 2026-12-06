import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'admin_ui.dart';

/// "Confirm it's you": the fresh email-code step before a sensitive admin
/// change (C5, approved by CLEMENCE as a reuse of the O3 email-code screen).
/// Not on the admin boards. Returns true once a 6-digit code is entered;
/// the server checks the code when wiring lands (REAUTH_REQUIRED).
Future<bool> confirmItsYou(BuildContext context, {required String email}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => _ConfirmItsYouDialog(email: email),
  );
  return ok ?? false;
}

class _ConfirmItsYouDialog extends StatefulWidget {
  const _ConfirmItsYouDialog({required this.email});

  final String email;

  @override
  State<_ConfirmItsYouDialog> createState() => _ConfirmItsYouDialogState();
}

class _ConfirmItsYouDialogState extends State<_ConfirmItsYouDialog> {
  final _code = TextEditingController();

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
              const SizedBox(height: 16),
              AdminPrimaryButton(
                label: 'Confirm',
                onPressed: _code.text.length == 6 ? () => Navigator.of(context).pop(true) : null,
              ),
              const SizedBox(height: 4),
              TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
            ],
          ),
        ),
      ),
    );
  }
}
