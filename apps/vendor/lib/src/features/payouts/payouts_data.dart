import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where one payout is, as the status pill in the schedule shows it.
/// Mirrors `payouts.status` in the backend contract.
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

/// One row of the payout schedule (a `payouts` record with its totals).
class PayoutRow {
  const PayoutRow({
    required this.id,
    required this.scheduledFor,
    required this.description,
    required this.membersPaidMinor,
    required this.feeMinor,
    this.reserveMinor = 0,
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

  /// New vendor reserve held back from this payout (0 when none).
  final int reserveMinor;
  final PayoutStatus status;

  /// What lands in the bank account (`payouts.amount_minor`).
  int get amountMinor => membersPaidMinor - feeMinor - reserveMinor;

  PayoutRow withStatus(PayoutStatus s) => PayoutRow(
    id: id,
    scheduledFor: scheduledFor,
    description: description,
    membersPaidMinor: membersPaidMinor,
    feeMinor: feeMinor,
    reserveMinor: reserveMinor,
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

/// A payout held until a member confirms setup (board: Glow Studio).
class DeliveryHold {
  const DeliveryHold({
    required this.payoutId,
    required this.memberName,
    required this.poolName,
    required this.poolId,
    required this.joinedOn,
  });

  final String payoutId;
  final String memberName;
  final String poolName;
  final String poolId;
  final DateTime joinedOn;
}

/// New vendor reserve: for the first 90 days a share of each payout is
/// held back and paid on [releaseOn] (`vendor_terms.reserve_bps`).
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
    this.hold,
    this.newVendorReserve,
    this.bankChangedOn,
  });

  final String currency;
  final int feeBps;

  /// Upcoming payouts first (by date), then past ones, as on the board.
  final List<PayoutRow> payouts;
  final PayoutBankAccount bankAccount;
  final int protectionReserveMinor;
  final int strikeCount;
  final DeliveryHold? hold;
  final NewVendorReserve? newVendorReserve;

  /// Set when the bank account was changed recently: payouts pause for
  /// 3 days while the new account is checked.
  final DateTime? bankChangedOn;

  DateTime? get pausedUntil => bankChangedOn?.add(const Duration(days: 3));

  int get feePercent => feeBps ~/ 100;
}

// The board's payout dates ("Tue 9 Dec", "Tue 25 Nov") are Tuesdays in
// 2025, not in 2026 (the boards' clock, Saturday 5 December 2026, where
// 9 December is a Wednesday). Kept as drawn until the board is corrected.
final _payflowRows = [
  PayoutRow(
    id: 'po-1209',
    scheduledFor: DateTime(2025, 12, 9),
    description: '6 pools, December billing',
    membersPaidMinor: 114000,
    feeMinor: 11400,
    status: PayoutStatus.sent,
  ),
  PayoutRow(
    id: 'po-1216',
    scheduledFor: DateTime(2025, 12, 16),
    description: '3 pools, December billing',
    membersPaidMinor: 76000,
    feeMinor: 7600,
    status: PayoutStatus.scheduled,
  ),
  PayoutRow(
    id: 'po-1223',
    scheduledFor: DateTime(2025, 12, 23),
    description: 'Leeds Salons pool, new member',
    membersPaidMinor: 13600,
    feeMinor: 1360,
    status: PayoutStatus.heldUntilDelivery,
  ),
  PayoutRow(
    id: 'po-1125',
    scheduledFor: DateTime(2025, 11, 25),
    description: '9 pools, November billing',
    membersPaidMinor: 182400,
    feeMinor: 18240,
    status: PayoutStatus.paid,
  ),
];

final _glowHold = DeliveryHold(
  payoutId: 'po-1223',
  memberName: 'Glow Studio',
  poolName: 'Leeds Salons',
  poolId: 'pool-7',
  joinedOn: DateTime(2026, 12, 2),
);

const _barclays = PayoutBankAccount(bankName: 'Barclays', last4: '4471', accountHolder: 'Payflow Ltd', verified: true);

/// Board V5: Payflow, an established vendor with no strikes.
final payflowPayouts = PayoutsData(
  currency: 'GBP',
  feeBps: 1000,
  payouts: _payflowRows,
  bankAccount: _barclays,
  protectionReserveMinor: 0,
  strikeCount: 0,
  hold: _glowHold,
);

/// Not on the board (owner-approved): a vendor in its first 90 days, with
/// 10% of each payout held in the new vendor reserve until 29 December.
final newVendorPayouts = PayoutsData(
  currency: 'GBP',
  feeBps: 1000,
  payouts: [
    for (final r in _payflowRows)
      PayoutRow(
        id: r.id,
        scheduledFor: r.scheduledFor,
        description: r.description,
        membersPaidMinor: r.membersPaidMinor,
        feeMinor: r.feeMinor,
        reserveMinor: (r.membersPaidMinor - r.feeMinor) ~/ 10,
        status: r.status,
      ),
  ],
  bankAccount: _barclays,
  protectionReserveMinor: 0,
  strikeCount: 0,
  hold: _glowHold,
  // 10% of the £1,026.00 sent and the £1,641.60 paid so far.
  newVendorReserve: NewVendorReserve(reserveBps: 1000, heldMinor: 26676, releaseOn: DateTime(2026, 12, 29)),
);

/// Not on the board (owner-approved): the bank account was changed today,
/// so payouts pause for 3 days while the new account is checked.
final bankPausedPayouts = PayoutsData(
  currency: 'GBP',
  feeBps: 1000,
  payouts: [for (final r in _payflowRows) r.status == PayoutStatus.sent ? r.withStatus(PayoutStatus.paused) : r],
  bankAccount: const PayoutBankAccount(
    bankName: 'Lloyds',
    last4: '2093',
    accountHolder: 'Payflow Ltd',
    verified: false,
  ),
  protectionReserveMinor: 0,
  strikeCount: 0,
  hold: _glowHold,
  bankChangedOn: DateTime(2026, 12, 5),
);

/// The signed-in vendor's payouts. Sample data until the portal reads the
/// `payouts` and `vendor_terms` tables; tests override it for other states.
final payoutsProvider = Provider<PayoutsData>((ref) => payflowPayouts);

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
