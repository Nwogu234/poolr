import 'package:meta/meta.dart';

import 'money.dart';
import 'pool.dart';

/// `business_members.role`.
enum MemberRole { owner, canJoin, invoicesOnly }

/// What the Account hub (board 12) shows under each row, for the signed-in
/// person and their business. Name, business and the default card come from
/// the account and wallet repositories.
@immutable
class AccountSummary {
  const AccountSummary({
    required this.role,
    required this.businessVerified,
    required this.standing,
    required this.paymentsOnTime,
    required this.paymentsDue,
    required this.openDisputes,
    required this.teamSize,
    this.nextPayment,
    this.nextPaymentAt,
    this.passkeyOnThisDevice = false,
  });

  /// `business_members.role` of the signed-in person.
  final MemberRole role;

  /// `businesses.verified_at` is set.
  final bool businessVerified;

  /// `profiles.standing`.
  final Standing standing;

  /// Payments made on time, out of [paymentsDue], from `charges`.
  final int paymentsOnTime;
  final int paymentsDue;

  /// The next scheduled charge, from `charges`.
  final Money? nextPayment;
  final DateTime? nextPaymentAt;

  /// Open `disputes` for the business.
  final int openDisputes;

  /// People in `business_members`.
  final int teamSize;

  /// A Face ID passkey is set up on this phone (device-local).
  final bool passkeyOnThisDevice;
}
