import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'json.dart';

/// [NotificationPrefsRepository] on the backend: reads
/// `notification_prefs` (own rows under RLS), saves with
/// `set_notification_pref`.
class SupabaseNotificationPrefsRepository implements NotificationPrefsRepository {
  SupabaseNotificationPrefsRepository(this._api);

  final PoolrApi _api;

  static const columns = ['kind', 'push', 'email'];

  @override
  Future<List<NotificationPref>> prefs() async {
    final rows = await _api.select('notification_prefs', columns: columns);
    return [
      for (final r in rows)
        if (str(r['kind']) case final kind?)
          NotificationPref(kind: kind, push: r['push'] != false, email: r['email'] != false),
    ];
  }

  @override
  Future<void> setPref(String kind, {required bool push, required bool email}) async {
    try {
      await _api.rpc<Object?>('set_notification_pref', params: {'p_kind': kind, 'p_push': push, 'p_email': email});
    } on PoolrRpcException catch (e) {
      // WRONG_STATE: money and security kinds are always on.
      throw NotificationPrefException(e.code);
    }
  }
}
