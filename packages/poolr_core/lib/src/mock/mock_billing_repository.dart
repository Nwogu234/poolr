import '../models/billing.dart';
import '../models/money.dart';
import '../models/wallet.dart';
import '../repositories/billing_repository.dart';
import '../repositories/reauth_required.dart';

/// Board "Payments and VAT invoices" sample data (Bright Dental, December 2026).
abstract final class BillingSampleData {
  static const _visa = PaymentCard(id: 'pm_4242', brand: 'visa', last4: '4242', isDefault: true);

  static final overview = BillingOverview(
    summary: const BillingSummary(year: 2026, spent: Money.whole(702, 'GBP'), saved: Money.whole(418, 'GBP')),
    upcoming: [
      UpcomingCharge(
        seatId: 's_shieldbox',
        vendorName: 'Shieldbox',
        amount: const Money.whole(24, 'GBP'),
        dueAt: DateTime(2026, 12, 12),
        card: _visa,
      ),
      UpcomingCharge(
        seatId: 's_clearcall',
        vendorName: 'Clearcall',
        amount: const Money.whole(38, 'GBP'),
        dueAt: DateTime(2026, 12, 19),
        card: _visa,
      ),
      const UpcomingCharge(seatId: 's_payflow', vendorName: 'Payflow', amount: Money.whole(38, 'GBP')),
    ],
    paid: [
      PaidCharge(
        chargeId: 'ch_sb_1182',
        vendorName: 'Shieldbox',
        amount: const Money.whole(24, 'GBP'),
        paidAt: DateTime(2026, 11, 12),
        invoiceNumber: 'SB-1182',
      ),
      PaidCharge(
        chargeId: 'ch_cc_0041',
        vendorName: 'Clearcall',
        amount: const Money.whole(38, 'GBP'),
        paidAt: DateTime(2026, 11, 19),
        invoiceNumber: 'CC-0041',
      ),
      PaidCharge(
        chargeId: 'ch_bd_0310',
        vendorName: 'Brightdesk',
        amount: const Money.whole(19, 'GBP'),
        paidAt: DateTime(2026, 11, 1),
        invoiceNumber: 'BD-0310',
        kind: ChargeKind.leaverMonth,
      ),
      PaidCharge(
        chargeId: 'ch_sb_1067',
        vendorName: 'Shieldbox',
        amount: const Money.whole(24, 'GBP'),
        paidAt: DateTime(2026, 10, 12),
        invoiceNumber: 'SB-1067',
        priceDroppedTo: const Money.whole(24, 'GBP'),
      ),
    ],
    details: const InvoiceDetails(invoiceEmail: 'accounts@brightdental.co.uk', vatNumber: 'GB 123 4567 89'),
  );
}

class MockBillingRepository implements BillingRepository {
  MockBillingRepository({this.requireReauth = true});

  /// The first invoice email change asks the person to confirm it's them,
  /// as the backend does without a recent sign-in.
  bool requireReauth;

  BillingOverview _overview = BillingSampleData.overview;

  @override
  Future<BillingOverview> overview(String businessId) async => _overview;

  @override
  Future<String?> invoiceUrl(String chargeId) async => null;

  @override
  Future<String?> yearInvoicesUrl(String businessId, int year) async => null;

  @override
  Future<void> setInvoiceEmail(String businessId, String email) async {
    if (requireReauth) {
      requireReauth = false;
      throw const ReauthRequiredException();
    }
    _withDetails(InvoiceDetails(invoiceEmail: email, vatNumber: _overview.details.vatNumber));
  }

  @override
  Future<void> setVatNumber(String businessId, String vatNumber) async {
    _withDetails(InvoiceDetails(invoiceEmail: _overview.details.invoiceEmail, vatNumber: vatNumber));
  }

  void _withDetails(InvoiceDetails details) {
    _overview = BillingOverview(
      summary: _overview.summary,
      upcoming: _overview.upcoming,
      paid: _overview.paid,
      details: details,
    );
  }
}
