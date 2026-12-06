import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'account_pages_mapper.dart';

/// Privacy and security. Only "Download my data" (`export-data`) is in the
/// contract; the rest falls back so the screen keeps working.
class SupabasePrivacyRepository implements PrivacyRepository {
  SupabasePrivacyRepository(this._api);

  final PoolrApi _api;

  /// Face ID / fingerprint unlock is device-local (never sent to Poolr).
  /// No biometric unlock is built into the app yet, so it reads as off.
  @override
  Future<AppUnlock> appUnlock() async => const AppUnlock(enabled: false);

  // CONTRACT GAP: no read of signed-in devices (label, last seen, this device
  // via p_device_id) and no revoke. Empty list: the screen hides the line.
  @override
  Future<List<SignedInDevice>> devices() async => const [];

  // CONTRACT GAP: "show initials instead of the business name" is not stored
  // anywhere, so it reads as off.
  @override
  Future<bool> showInitials() async => false;

  // CONTRACT GAP: no setter. Refused so the switch flips back rather than
  // pretending other members now see initials.
  @override
  Future<void> setShowInitials(bool value) async =>
      throw UnsupportedError('show initials is not in the API contract yet');

  /// `export-data` edge function: `{download_url, expires_at}`, a link that
  /// works for 15 minutes. `REAUTH_REQUIRED` arrives as
  /// [ReauthRequiredException] (the screen wraps this in withReauth);
  /// `RATE_LIMITED` (3 a day) and other refusals as `PoolrRpcException`.
  @override
  Future<Uri> exportMyData() async => exportLinkFrom(await _api.invoke<Object?>('export-data'));
}
