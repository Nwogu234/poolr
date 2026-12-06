import '../models/billing.dart';

/// Payment history, VAT invoices and invoice details for a business.
abstract interface class BillingRepository {
  Future<BillingOverview> overview(String businessId);

  /// A short-lived link to one VAT invoice PDF (`invoice-pdf`), or null
  /// when it can't be opened yet.
  Future<String?> invoiceUrl(String chargeId);

  /// A short-lived link to every VAT invoice of [year] in one download, or
  /// null when it can't be made yet.
  Future<String?> yearInvoicesUrl(String businessId, int year);

  /// `set_invoice_email`. Owner only; throws REAUTH_REQUIRED without a
  /// recent sign-in (C5).
  Future<void> setInvoiceEmail(String businessId, String email);

  Future<void> setVatNumber(String businessId, String vatNumber);
}
