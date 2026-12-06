import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../data/admin_api.dart';
import '../providers.dart';
import '../widgets/confirm_its_you.dart';

/// Runs [action]; if the server answers REAUTH_REQUIRED (money decisions,
/// rule and staff changes), asks "Confirm it's you" and, once confirmed,
/// runs [action] exactly once more. If they back out, the original error
/// reaches the caller so the screen can stay as it was.
Future<T> withReauth<T>(BuildContext context, WidgetRef ref, Future<T> Function() action) async {
  try {
    return await action();
  } on AdminApiException catch (e) {
    if (e.code != 'REAUTH_REQUIRED' || !context.mounted) rethrow;
    final ok = await confirmItsYou(context, email: ref.read(staffUserProvider).email);
    if (!ok) rethrow;
  }
  return action();
}
