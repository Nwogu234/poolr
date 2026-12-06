import 'package:poolr_supabase/poolr_supabase.dart';

/// Kinds of new `pool_events` rows for one pool (channel `pool:{pool_id}`).
///
/// The realtime stream first sends the rows already there, then the whole
/// list again on every change; this yields only the `kind` of rows that
/// were not seen before. Rows carry `kind` and `seats_now` only, so the
/// repositories re-fetch on each event. CONTRACT GAP: the `pool_events`
/// columns are not listed in data-model.md; `id` and `pool_id` are assumed.
Stream<String> poolEventKinds(PoolrApi api, String poolId) {
  Set<Object?>? seen;
  return api.stream('pool_events', primaryKey: const ['id'], eqColumn: 'pool_id', eqValue: poolId).expand((rows) {
    final known = seen;
    if (known == null) {
      seen = {for (final r in rows) r['id']};
      return const <String>[];
    }
    return [
      for (final r in rows)
        if (known.add(r['id'])) r['kind'] is String ? r['kind']! as String : '',
    ];
  });
}
