import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/backend.dart';
import 'payouts_repository.dart';

/// Where one payout is, as the status pill in the schedule shows it.
/// From `vendor_payouts().rows[].status` and `held`, plus the bank-change pause.
enum PayoutStatus { sent, scheduled, heldUntilDelivery, paid, paused }

extension PayoutStatusLabel on PayoutStatus {
  String get label => switch (this) {
    PayoutStatus.sent => 'Sent',
    PayoutStatus.scheduled => 'Scheduled',
    PayoutStatus.heldUntilDelivery => 'Held until delivery',
    PayoutStatus.paid => 'Paid',
    PayoutStatus.paused => 'Paused',
  };
}

/// One row of the payout schedule (a row of `vendor_payouts().rows`).
class PayoutRow {
  const PayoutRow({
    required this.id,
    required this.scheduledFor,
    required this.description,
    required this.membersPaidMinor,
    required this.feeMinor,
    this.reserveMinor = 0,
    required this.amountMinor,
    required this.status,
  });

  final String id;
  final DateTime scheduledFor;

  /// "6 pools, December billing".
  final String description;

  /// What members paid in, before Poolr's fee.
  final int membersPaidMinor;

  /// Poolr's fee, a positive number shown as "−£114.00".
  final int feeMinor;

  /// Reserve held back from this payout (0 when none).
  final int reserveMinor;

  /// What lands in the bank account (`you_receive_minor`).
  final int amountMinor;
  final PayoutStatus status;

  PayoutRow withStatus(PayoutStatus s) => PayoutRow(
    id: id,
    scheduledFor: scheduledFor,
    description: description,
    membersPaidMinor: membersPaidMinor,
    feeMinor: feeMinor,
    reserveMinor: reserveMinor,
    amountMinor: amountMinor,
    status: s,
  );
}

/// The payout bank account. Only the bank name and the last 4 digits are
/// ever kept on the client, never the full account number.
class PayoutBankAccount {
  const PayoutBankAccount({
    required this.bankName,
    required this.last4,
    required this.accountHolder,
    required this.verified,
  });

  final String bankName;
  final String last4;
  final String accountHolder;

  /// False while Stripe checks a newly changed account.
  final bool verified;

  /// "Barclays ••4471".
  String get masked => '$bankName ••$last4';
}

/// Money held until a member's setup is done (board: Glow Studio), one item
/// of `vendor_payouts().held_until_delivery.items`.
class DeliveryHold {
  const DeliveryHold({
    required this.seatId,
    required this.memberName,
    required this.poolName,
    required this.poolId,
    required this.joinedOn,
    required this.amountMinor,
  });

  final String seatId;
  final String memberName;
  final String poolName;
  final String poolId;
  final DateTime joinedOn;
  final int amountMinor;
}

/// New vendor reserve: for the first 90 days a share of each payout is
/// held back and paid on [releaseOn].
class NewVendorReserve {
  const NewVendorReserve({required this.reserveBps, required this.heldMinor, required this.releaseOn});

  final int reserveBps;
  final int heldMinor;
  final DateTime releaseOn;

  int get percent => reserveBps ~/ 100;
}

/// Everything the Payouts page shows for one vendor.
class PayoutsData {
  const PayoutsData({
    required this.currency,
    required this.feeBps,
    required this.payouts,
    required this.bankAccount,
    required this.protectionReserveMinor,
    required this.strikeCount,
    this.heldUntilDeliveryMinor = 0,
    this.heldByProblemReportsMinor = 0,
    this.hold,
    this.newVendorReserve,
    this.pausedUntil,
  });

  final String currency;

  /// Poolr's fee in basis points, null when no payout has a fee yet.
  final int? feeBps;

  /// Upcoming payouts first (by date), then past ones, as on the board.
  final List<PayoutRow> payouts;

  /// Null until the vendor's bank account is known.
  final PayoutBankAccount? bankAccount;
  final int protectionReserveMinor;
  final int strikeCount;

  /// Everything held until members' setups are done.
  final int heldUntilDeliveryMinor;

  /// Held while a member's problem report is looked at. Not on the board.
  final int heldByProblemReportsMinor;

  /// The first item held until delivery (the board shows one).
  final DeliveryHold? hold;
  final NewVendorReserve? newVendorReserve;

  /// Set when the bank account was changed recently: payouts pause while
  /// the new account is checked.
  final DateTime? pausedUntil;

  int? get feePercent => feeBps == null ? null : feeBps! ~/ 100;
}

/// The signed-in vendor's payouts, from `vendor_payouts(p_vendor_id)`.
/// Owner and finance only: the support role gets NOT_ALLOWED.
final payoutsProvider = FutureProvider<PayoutsData>((ref) async {
  final vendor = ref.watch(currentVendorProvider);
  if (vendor == null) throw StateError('No vendor selected');
  return PayoutsRepository(ref.watch(poolrApiProvider)).load(vendor);
});

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "Tue 9 Dec".
String payoutDateShort(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1].substring(0, 3)}';

/// "Tue 9 December".
String payoutDateLong(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

/// "2 December".
String dayMonth(DateTime d) => '${d.day} ${_months[d.month - 1]}';
