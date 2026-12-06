import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

/// JSON from docs/contract (Poolr Pro: `profiles.pro_status`,
/// `pro_renews_at`, `pro-checkout`, `pro-cancel`) -> poolr_core models.
/// Pure functions.

/// The `profiles` columns Pro reads, by name.
const proProfileColumns = ['is_pro', 'pro_status', 'pro_renews_at'];

/// A `profiles` row -> [ProStatus]. No row is no Pro. An unknown status
/// falls back to `is_pro` (the backend keeps both in step).
ProStatus proStatusFromRow(Map<String, Object?>? row) {
  if (row == null) return ProStatus.none;
  final state = switch (row['pro_status']) {
    'active' => ProState.active,
    'cancelling' => ProState.cancelling,
    'past_due' => ProState.pastDue,
    'none' => ProState.none,
    _ => row['is_pro'] == true ? ProState.active : ProState.none,
  };
  return ProStatus(state, renewsAt: state == ProState.none ? null : _time(row['pro_renews_at']));
}

/// `pro-checkout` -> [ProCheckout]. Throws [FormatException] when a field is
/// missing, so the screen shows its plain failure message.
ProCheckout proCheckoutFromJson(Object? json) {
  if (json is! Map) throw const FormatException('pro-checkout');
  final secret = json['client_secret'];
  final key = json['ephemeral_key'];
  final customer = json['customer_id'];
  if (secret is! String || key is! String || customer is! String || secret.isEmpty || customer.isEmpty) {
    throw const FormatException('pro-checkout');
  }
  return ProCheckout(clientSecret: secret, ephemeralKey: key, customerId: customer);
}

/// `pro-cancel` -> the time Pro ends (UTC), or null if not given.
DateTime? proCancelFromJson(Object? json) => json is Map ? _time(json['pro_renews_at']) : null;

/// `pro-checkout` / `pro-cancel` errors: REAUTH_REQUIRED by type, the Pro
/// codes as [ProException]; the rest unchanged. Switches on the code only.
Object mapProError(Object error) => switch (error) {
  PoolrRpcException(code: ReauthRequiredException.code) => const ReauthRequiredException(),
  PoolrRpcException(code: final c)
      when c == ProException.wrongState || c == ProException.rateLimited || c == ProException.accountFrozen =>
    ProException(c),
  _ => error,
};

DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;
