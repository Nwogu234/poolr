import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend_mode.dart';
import 'fake_admin_api.dart';

/// Error from an admin RPC, carrying the contract's error code
/// (docs/contract/api-contract.md, "Errors"), e.g. REAUTH_REQUIRED.
class AdminApiException implements Exception {
  const AdminApiException(this.code, [this.message]);

  final String code;
  final String? message;

  @override
  String toString() => 'AdminApiException($code${message == null ? '' : ': $message'})';
}

/// The one door from the admin portal to the backend. Screens read through
/// the admin read RPCs and write only through the admin action RPCs named
/// in the contract; nothing inserts into tables.
abstract interface class AdminApi {
  /// Calls the Postgres function [fn] with [params] (contract names, `p_`
  /// prefixed) and returns its decoded JSON result. Throws
  /// [AdminApiException] with the contract's error code.
  Future<Object?> rpc(String fn, [Map<String, Object?> params = const {}]);
}

/// Chosen in one place: `main` overrides this with `SupabaseAdminApi` in a
/// Supabase build. The sample-data fake refuses to exist in such a build.
final adminApiProvider = Provider<AdminApi>((ref) {
  if (ref.watch(backendModeProvider) == BackendMode.supabase) throw SampleDataInRealBuild('FakeAdminApi');
  return FakeAdminApi();
});

/// JSON helpers for repositories.
extension JsonX on Object? {
  Map<String, Object?> get asMap => (this as Map).cast<String, Object?>();
  List<Map<String, Object?>> get asMapList => (this as List).map((e) => (e as Map).cast<String, Object?>()).toList();
}
