import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'money_mapper.dart';

/// The business's default card (brand and last 4 only) and where its VAT
/// invoices go, for the join flow and the Account hub.
class SupabaseWalletRepository implements WalletRepository {
  SupabaseWalletRepository(this._api, {required this.businessId, this.fallbackEmail});

  final PoolrApi _api;

  /// The signed-in business, or null when there is none.
  final Future<String?> Function() businessId;

  /// Used when the business has no invoice email yet (e.g. the signed-in
  /// person's email).
  final String? Function()? fallbackEmail;

  /// The default card, or null when the business has no saved card.
  @override
  Future<PaymentCard?> defaultCard() async {
    final id = await businessId();
    if (id == null) return null;
    final rows = await _api.select('payment_methods', columns: paymentMethodColumns, eq: {'business_id': id});
    final cards = paymentMethodsFromRows(rows);
    for (final c in cards) {
      if (c.isDefault) return c.card;
    }
    return null;
  }

  /// `businesses.invoice_email`, else [fallbackEmail], else empty.
  @override
  Future<String> invoiceEmail() async {
    final id = await businessId();
    if (id != null) {
      final rows = await _api.select('businesses', columns: const ['id', 'invoice_email'], eq: {'id': id}, limit: 1);
      final email = rows.isEmpty ? null : rows.first['invoice_email'];
      if (email is String && email.isNotEmpty) return email;
    }
    return fallbackEmail?.call() ?? '';
  }
}
