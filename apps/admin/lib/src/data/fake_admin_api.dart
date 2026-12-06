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
        ...queueFixtures,
        ...vettingFixtures,
        ...inspectionsFixtures,
        ...disputesFixtures,
        ...vendorsFixtures,
        ...resourcesFixtures,
        ...rulesFixtures,
        ...?extra,
      };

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
