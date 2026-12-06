import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../auth/auth_page.dart' show authErrorText;
import '../data/backend.dart';
import 'confirm_code_dialog.dart';

/// Runs [action]. If the backend answers REAUTH_REQUIRED (bank and team
/// changes, C5), emails a fresh code, shows "Confirm it's you", and runs
/// [action] once more after the server has accepted the code. Returns
/// null if the person closed the dialog.
Future<T?> withReauth<T>(BuildContext context, WidgetRef ref, Future<T> Function() action) async {
  try {
    return await action();
  } on ReauthRequiredException {
    if (!context.mounted) return null;
    final ok = await confirmItsYou(context, ref);
    if (ok != true) return null;
    return action();
  }
}

/// Emails the signed-in person a code and asks for it; true once the
/// server accepted it.
Future<bool?> confirmItsYou(BuildContext context, WidgetRef ref) async {
  final auth = ref.read(authRepositoryProvider);
  final email = ref.read(sessionProvider)?.email ?? '';
  await auth.sendReauthCode();
  if (!context.mounted) return null;
  return showConfirmCodeDialog(
    context,
    email: email,
    verify: (code) async {
      try {
        await auth.confirmReauthCode(code);
        return null;
      } on PoolrRpcException catch (e) {
        return authErrorText(e.code);
      }
    },
  );
}
