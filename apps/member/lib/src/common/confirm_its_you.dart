import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// C5. When an action fails with REAUTH_REQUIRED, ask the person to confirm
/// it's them with a fresh email code (the O3 screen titled "Confirm it's you":
/// "We've sent a code to [email] to confirm this change."), then retry.
///
/// Returns true once the code is confirmed, false if they back out.
/// Placeholder: always confirms until the step is built.
Future<bool> confirmItsYou(BuildContext context, WidgetRef ref) async => true;

/// Runs [action]; if it fails with REAUTH_REQUIRED, asks the person to
/// confirm it's them and runs it once more.
Future<T> withReauth<T>(BuildContext context, WidgetRef ref, Future<T> Function() action) async {
  try {
    return await action();
  } on Object catch (e) {
    if (!e.toString().contains('REAUTH_REQUIRED') || !context.mounted) rethrow;
    if (!await confirmItsYou(context, ref)) rethrow;
    return action();
  }
}
