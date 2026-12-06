import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'money_mapper.dart';

/// Payments and VAT invoices for a business, from what the contract has:
/// the business's own `charges` (named columns; the column grant hides
/// Poolr's fee and the vendor's share), `my_pools` and `my_pools_summary`,
/// `businesses.invoice_email`, the seats' cards, and `invoice-pdf`.
// CONTRACT GAP: no billing_overview(p_business_id); this assembles the
// screen from several reads.
class SupabaseBillingRepository implements BillingRepository {
  SupabaseBillingRepository(this._api, {required this.trustedHosts, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final PoolrApi _api;

  /// Hosts an invoice link may open on (the app's and the Supabase
  /// project's). Any other link, or a non-https one, is refused.
  final Set<String> trustedHosts;

  final DateTime Function() _clock;

  @override
  Future<BillingOverview> overview(String businessId) async {
    final eq = {'business_id': businessId};
    final got = await Future.wait<Object?>([
      _api.select('charges', columns: chargeColumns, eq: eq, orderBy: 'created_at', descending: true),
      _api.rpc<Object?>('my_pools', params: {'p_business_id': businessId}),
      _api.rpc<Object?>('my_pools_summary', params: {'p_business_id': businessId}),
      _api.select('businesses', columns: const ['id', 'invoice_email'], eq: {'id': businessId}, limit: 1),
      _api.select('pool_seats', columns: seatCardColumns, eq: eq),
      _api.select('payment_methods', columns: paymentMethodColumns, eq: eq),
    ]);
    final charges = got[0]! as List<Map<String, Object?>>;
    final pools = got[1];
    final summary = got[2];
    final business = got[3]! as List<Map<String, Object?>>;
    final seats = got[4]! as List<Map<String, Object?>>;
    final cards = paymentMethodsFromRows(got[5]! as List<Map<String, Object?>>);

    final vendorNames = {
      for (final MapEntry(:key, :value) in myPoolsBySeat(pools).entries)
        if (value['vendor_name'] case final String name) key: name,
    };
    final currency = summaryCurrency(summary, charges);
    final year = _clock().toUtc().year;
    final saved = summary is Map ? moneyOf(summary['saved_this_year_minor'], currency) : Money(0, currency);
    final email = business.isEmpty ? null : business.first['invoice_email'];

    return BillingOverview(
      summary: BillingSummary(year: year, spent: spentInYear(charges, year, currency), saved: saved),
      upcoming: upcomingFrom(pools, cardBySeatFrom(seats, cards)),
      paid: paidChargesFrom(charges, vendorNames),
      // CONTRACT GAP: no businesses.vat_number; null hides the value.
      details: InvoiceDetails(invoiceEmail: email is String ? email : ''),
    );
  }

  /// `invoice-pdf` {charge_id} -> {signed_url}. Null (the screen says "not
  /// available yet") when there's no link or it isn't https on a trusted
  /// host.
  @override
  Future<String?> invoiceUrl(String chargeId) async {
    final Object? res;
    try {
      res = await _api.invoke<Object?>('invoice-pdf', body: {'charge_id': chargeId});
    } on Object catch (e, st) {
      Error.throwWithStackTrace(mapBillingError(e), st);
    }
    final url = res is Map ? res['signed_url'] : null;
    return url is String && isTrustedLink(url, trustedHosts) ? url : null;
  }

  // CONTRACT GAP: no all-invoices-for-a-year download (invoices-year
  // {business_id, year}); null shows "not available yet".
  @override
  Future<String?> yearInvoicesUrl(String businessId, int year) async => null;

  /// `set_invoice_email` (owner; REAUTH_REQUIRED).
  @override
  Future<void> setInvoiceEmail(String businessId, String email) async {
    try {
      await _api.rpc<Object?>('set_invoice_email', params: {'p_business_id': businessId, 'p_email': email.trim()});
    } on Object catch (e, st) {
      Error.throwWithStackTrace(mapBillingError(e), st);
    }
  }

  // CONTRACT GAP: no VAT number column or setter. Fails, so the screen shows
  // its "couldn't change" message rather than pretending it saved.
  @override
  Future<void> setVatNumber(String businessId, String vatNumber) async =>
      throw const PoolrRpcException('NOT_SUPPORTED', hint: 'VAT number is not in the API yet.');
}
