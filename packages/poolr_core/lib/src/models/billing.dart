import 'package:meta/meta.dart';

import 'money.dart';
import 'wallet.dart';

/// `charges.kind`.
enum ChargeKind { poolPeriod, oneOff, leaverMonth }

/// The totals card on Payments and invoices: spent this year and saved
/// against full price.
@immutable
class BillingSummary {
  const BillingSummary({required this.year, required this.spent, required this.saved});

  final int year;
  final Money spent;
  final Money saved;
}

/// A charge still to come ("Coming up"). [dueAt] is null while the pool
/// hasn't started; [card] is the seat's card (brand and last 4 only).
@immutable
class UpcomingCharge {
  const UpcomingCharge({required this.seatId, required this.vendorName, required this.amount, this.dueAt, this.card});

  final String seatId;
  final String vendorName;
  final Money amount;
  final DateTime? dueAt;
  final PaymentCard? card;
}

/// A paid charge with its VAT invoice ("Paid").
@immutable
class PaidCharge {
  const PaidCharge({
    required this.chargeId,
    required this.vendorName,
    required this.amount,
    required this.paidAt,
    required this.invoiceNumber,
    this.kind = ChargeKind.poolPeriod,
    this.priceDroppedTo,
  });

  final String chargeId;
  final String vendorName;
  final Money amount;
  final DateTime paidAt;

  /// `charges.invoice_number`, e.g. "SB-1182".
  final String invoiceNumber;
  final ChargeKind kind;

  /// Set when this charge was the first at a lower pool price.
  final Money? priceDroppedTo;
}

/// Where VAT invoices go and the VAT number printed on them.
@immutable
class InvoiceDetails {
  const InvoiceDetails({required this.invoiceEmail, this.vatNumber});

  /// `businesses.invoice_email`.
  final String invoiceEmail;
  final String? vatNumber;
}

/// Everything the Payments and invoices screen shows.
@immutable
class BillingOverview {
  const BillingOverview({required this.summary, required this.upcoming, required this.paid, required this.details});

  final BillingSummary summary;
  final List<UpcomingCharge> upcoming;
  final List<PaidCharge> paid;
  final InvoiceDetails details;
}
