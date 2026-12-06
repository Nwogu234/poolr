import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../../data/backend.dart';

/// Whether a reviewer test login is saved (`vendor_test_login_status`).
/// The login itself is never read back.
class TestLoginStatus {
  const TestLoginStatus({required this.saved, this.savedAt});

  factory TestLoginStatus.fromJson(Object? json) {
    final j = json is Map ? json : const <String, Object?>{};
    final at = j['saved_at'];
    return TestLoginStatus(saved: j['saved'] == true, savedAt: at is String ? DateTime.tryParse(at)?.toLocal() : null);
  }

  final bool saved;
  final DateTime? savedAt;
}

/// The reviewer test login, kept in Supabase Vault: write-only for the
/// vendor (owner only).
class TestLoginRepository {
  const TestLoginRepository(this._api);

  final PoolrApi _api;

  Future<TestLoginStatus> status(String vendorId) async =>
      TestLoginStatus.fromJson(await _api.rpc<Object?>('vendor_test_login_status', params: {'p_vendor_id': vendorId}));

  /// Saves [value] (replacing any earlier one). The server refuses card or
  /// bank details with a hint.
  Future<void> save(String vendorId, String value) =>
      _api.rpc<Object?>('set_vendor_test_login', params: {'p_vendor_id': vendorId, 'p_value': value});

  Future<void> delete(String vendorId) =>
      _api.rpc<Object?>('delete_vendor_test_login', params: {'p_vendor_id': vendorId});
}

final testLoginRepositoryProvider = Provider<TestLoginRepository>(
  (ref) => TestLoginRepository(ref.watch(poolrApiProvider)),
);

/// Whether the signed-in vendor has a test login saved. Null when it
/// can't be read: the "Saved on" line is then hidden.
final testLoginStatusProvider = FutureProvider<TestLoginStatus?>((ref) async {
  final vendorId = ref.watch(currentVendorProvider.select((v) => v?.vendorId));
  if (vendorId == null) return null;
  try {
    return await ref.watch(testLoginRepositoryProvider).status(vendorId);
  } on PoolrRpcException {
    return null;
  }
});
