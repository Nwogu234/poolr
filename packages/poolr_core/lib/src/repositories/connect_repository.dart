import '../models/connect.dart';

/// Start a pool (board 10) and Connect pools.
abstract interface class ConnectRepository {
  /// `start-pool-search`: forming pools that fit what the business needs.
  Future<List<PoolSuggestion>> suggest(String need);

  /// Is this vendor on Poolr?
  Future<VendorLookup> lookupVendor(String name);

  /// `start_connect_pool`. Throws [ProRequiredException] without Pro.
  Future<String> start(String vendorName);

  Stream<ConnectPool> watch(String id);

  Future<void> join(String id);

  /// `invite_vendor_to_poolr`: ask Poolr to invite the vendor, by email
  /// when given. Members only.
  Future<void> askToInvite(String id, {String? email});
}

/// Pro: `businesses.pro_until`.
abstract interface class ProRepository {
  Stream<bool> watchIsPro();
}

/// `invite_vendor_to_poolr` refused the email: `INVALID_INPUT` (not an
/// email address) or `RATE_LIMITED` (3 invite emails a day per person).
class VendorInviteException implements Exception {
  const VendorInviteException(this.code);

  static const invalidInput = 'INVALID_INPUT';
  static const rateLimited = 'RATE_LIMITED';

  final String code;

  @override
  String toString() => 'VendorInviteException($code)';
}

/// `start_connect_pool` or `join_connect_pool` refused: `INVALID_INPUT`
/// (a name with a web or email address), `WRONG_STATE` (the vendor is on
/// Poolr now, or the pool closed), `RATE_LIMITED` (3 starts a day) or
/// `POOL_FULL`.
class ConnectPoolException implements Exception {
  const ConnectPoolException(this.code);

  static const invalidName = 'INVALID_INPUT';
  static const wrongState = 'WRONG_STATE';
  static const rateLimited = 'RATE_LIMITED';
  static const poolFull = 'POOL_FULL';

  final String code;

  @override
  String toString() => 'ConnectPoolException($code)';
}

class ProRequiredException implements Exception {
  const ProRequiredException();
}
