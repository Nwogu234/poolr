import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../data/feed/supabase_notification_prefs_repository.dart';
import '../../providers.dart';

/// Where notification preferences are read and saved. Mock until Supabase.
final notificationPrefsRepositoryProvider = Provider<NotificationPrefsRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseNotificationPrefsRepository(ref.watch(poolrApiProvider))
      : MockNotificationPrefsRepository(),
);

/// Which board switches are on.
class NotificationSettingsController extends AsyncNotifier<Map<NotificationTopic, bool>> {
  NotificationPrefsRepository get _repo => ref.read(notificationPrefsRepositoryProvider);

  @override
  Future<Map<NotificationTopic, bool>> build() async {
    final saved = {for (final p in await ref.watch(notificationPrefsRepositoryProvider).prefs()) p.kind: p.on};
    // No row means the default: push on.
    return {for (final t in NotificationTopic.values) t: saved[t.kind] ?? true};
  }

  /// Flips a switch at once and saves it; puts it back if saving fails.
  Future<void> set(NotificationTopic topic, bool on) async {
    final before = state.value;
    if (before == null) return;
    state = AsyncData({...before, topic: on});
    try {
      await _repo.setPref(topic.kind, push: on, email: on);
    } on Object {
      state = AsyncData({...state.value ?? before, topic: before[topic] ?? !on});
      rethrow;
    }
  }
}

final notificationSettingsProvider =
    AsyncNotifierProvider.autoDispose<NotificationSettingsController, Map<NotificationTopic, bool>>(
      NotificationSettingsController.new,
    );
