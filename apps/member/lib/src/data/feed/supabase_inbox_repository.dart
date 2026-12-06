import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../../l10n.dart';
import 'inbox_mapper.dart';
import 'json.dart';

/// [InboxRepository] on the backend: the member's own `notifications`
/// rows, live over realtime (`inbox:{user_id}`), with the copy written in
/// the app.
class SupabaseInboxRepository implements InboxRepository {
  SupabaseInboxRepository(this._api, {required this.userId, required this.l10n});

  final PoolrApi _api;

  /// The signed-in user's id (RLS shows only their rows; the filter keeps
  /// the realtime channel to them).
  final String Function() userId;

  /// Strings for the copy, in the app's current language.
  final AppLocalizations Function() l10n;

  @override
  Stream<List<InboxItem>> watchItems() => _api
      .stream('notifications', primaryKey: const ['id'], eqColumn: 'user_id', eqValue: userId())
      .map((rows) => inboxItemsFromRows(rows, l10n()));

  /// `mark_notifications_read`: marks [ids] read, or every unread message
  /// when null. Returns how many changed.
  ///
  /// Not on [InboxRepository] (the screen does not mark messages read yet).
  Future<int> markRead([List<String>? ids]) async {
    final data = await _api.rpc<Object?>('mark_notifications_read', params: {'p_ids': ids});
    return integer(object(data)['count']) ?? 0;
  }
}
