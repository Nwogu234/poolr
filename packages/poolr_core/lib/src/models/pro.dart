import 'package:meta/meta.dart';

/// What `pro-checkout` returns: everything Stripe's PaymentSheet needs to
/// take the Pro subscription's first payment. Pro switches on only when
/// Stripe's webhook confirms that payment (`profiles.pro_status`).
@immutable
class ProCheckout {
  const ProCheckout({required this.clientSecret, required this.ephemeralKey, required this.customerId});

  /// The first invoice's PaymentIntent client secret. Short-lived; never log
  /// or store it.
  final String clientSecret;

  /// Stripe ephemeral key for [customerId]. Never log or store it.
  final String ephemeralKey;
  final String customerId;

  @override
  String toString() => 'ProCheckout(customer: $customerId)';
}

/// `profiles.pro_status`.
enum ProState {
  none,
  active,

  /// Cancelled; Pro stays on until [ProStatus.renewsAt].
  cancelling,

  /// A renewal payment failed; Pro stays on while Stripe retries.
  pastDue,
}

/// The signed-in person's Pro subscription: `profiles.pro_status` and
/// `pro_renews_at`.
@immutable
class ProStatus {
  const ProStatus(this.state, {this.renewsAt});

  static const none = ProStatus(ProState.none);

  final ProState state;

  /// When Pro renews (or, while [ProState.cancelling], ends). UTC.
  final DateTime? renewsAt;

  bool get isPro => state != ProState.none;

  @override
  bool operator ==(Object other) => other is ProStatus && other.state == state && other.renewsAt == renewsAt;

  @override
  int get hashCode => Object.hash(state, renewsAt);

  @override
  String toString() => 'ProStatus($state, renewsAt: $renewsAt)';
}

/// `pro-checkout` or `pro-cancel` refused: `WRONG_STATE` (checkout: already
/// Pro; cancel: no Pro to cancel), `RATE_LIMITED` (5 checkouts an hour) or
/// `ACCOUNT_FROZEN`.
class ProException implements Exception {
  const ProException(this.code);

  static const wrongState = 'WRONG_STATE';
  static const rateLimited = 'RATE_LIMITED';
  static const accountFrozen = 'ACCOUNT_FROZEN';

  final String code;

  @override
  String toString() => 'ProException($code)';
}
