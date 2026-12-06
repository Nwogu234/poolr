import '../features/disputes/disputes_fixtures.dart';
import '../features/inspections/inspections_fixtures.dart';
import '../features/queue/queue_fixtures.dart';
import '../features/resources/resources_fixtures.dart';
import '../features/rules/rules_fixtures.dart';
import '../features/vendors/vendors_fixtures.dart';
import '../features/vetting/vetting_fixtures.dart';
import 'admin_api.dart';

typedef FakeHandler = Object? Function(Map<String, Object?> params);

/// Answers admin RPCs locally with the boards' sample data, shaped exactly
/// as the contract's return values, so the portal runs before any backend
/// is deployed. Each page keeps its own fixtures next to its screen.
class FakeAdminApi implements AdminApi {
  FakeAdminApi({Map<String, FakeHandler>? extra})
    : _handlers = {
        ..._combine([
          queueFixtures,
          vettingFixtures,
          inspectionsFixtures,
          disputesFixtures,
          vendorsFixtures,
          resourcesFixtures,
          rulesFixtures,
        ]),
        ...?extra,
      };

  /// Merges the pages' fixtures. A table read that several pages answer
  /// (`table:vendors`) returns every page's rows that match the read's
  /// filters, so pages never overwrite each other's sample rows.
  /// Any other duplicate RPC is a mistake in the fixtures.
  static Map<String, FakeHandler> _combine(List<Map<String, FakeHandler>> pages) {
    final all = <String, List<FakeHandler>>{};
    for (final page in pages) {
      page.forEach((fn, h) => (all[fn] ??= []).add(h));
    }
    return {
      for (final MapEntry(key: fn, value: hs) in all.entries)
        fn: hs.length == 1
            ? hs.single
            : fn.startsWith('table:')
            ? (p) => [
                for (final h in hs)
                  for (final row in (h(p) as List).cast<Map<String, Object?>>())
                    if (_matches(row, p)) row,
              ].take((p['limit'] as num?)?.toInt() ?? 1 << 30).toList()
            : throw StateError('Two pages fake $fn; give it one fixture.'),
    };
  }

  /// Equality filters of a table read (everything but `order` and `limit`).
  static bool _matches(Map<String, Object?> row, Map<String, Object?> p) =>
      p.entries.every((f) => f.key == 'order' || f.key == 'limit' || row[f.key] == f.value);

  final Map<String, FakeHandler> _handlers;

  /// Every call made, for tests.
  final calls = <(String, Map<String, Object?>)>[];

  @override
  Future<Object?> rpc(String fn, [Map<String, Object?> params = const {}]) async {
    calls.add((fn, params));
    final h = _handlers[fn];
    if (h == null) throw AdminApiException('NOT_FOUND', 'No fake for $fn');
    return h(params);
  }
}
