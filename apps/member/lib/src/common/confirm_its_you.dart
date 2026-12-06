import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';

import '../features/onboarding/email_code_screen.dart';
import '../providers.dart';

/// C5. Asks the person to confirm it's them with a fresh email code: the O3
/// email-code screen titled "Confirm it's you", "We've sent a code to
/// [email] to confirm this change."
///
/// Sends the code to the signed-in user's own email, then shows the screen.
/// Returns true only once the account repository has confirmed the code and
/// a fresh session is in place; false if they back out or nobody is signed
/// in.
Future<bool> confirmItsYou(BuildContext context, WidgetRef ref) async {
  final account = ref.read(accountRepositoryProvider);
  final email = account.currentUser?.email;
  if (email == null || email.isEmpty) return false;
  await account.sendReauthCode();
  if (!context.mounted) return false;
  final confirmed = await Navigator.of(
    context,
    rootNavigator: true,
  ).push<bool>(MaterialPageRoute(builder: (_) => EmailCodeScreen.reauth(email: email)));
  return confirmed ?? false;
}

/// Runs [action]; if it fails with [ReauthRequiredException]
/// (REAUTH_REQUIRED), asks the person to confirm it's them and, only once
/// that is confirmed, runs [action] exactly once more. A second
/// REAUTH_REQUIRED, or any other error, reaches the caller.
///
/// If they back out, the original [ReauthRequiredException] is rethrown, so
/// the caller can leave things as they were.
Future<T> withReauth<T>(BuildContext context, WidgetRef ref, Future<T> Function() action) async {
  try {
    return await action();
  } on ReauthRequiredException {
    if (!context.mounted) rethrow;
    final confirmed = await confirmItsYou(context, ref);
    if (!confirmed) rethrow;
  }
  return action();
}
