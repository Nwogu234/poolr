import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

/// The signed-in vendor as the sidebar footer shows it
/// ("Payflow Ltd · United Kingdom · GBP").
class VendorIdentity {
  const VendorIdentity({
    required this.businessName,
    required this.shortName,
    required this.country,
    required this.currency,
  });

  final String businessName;

  /// Name used in greetings ("Good evening, Payflow").
  final String shortName;
  final String country;
  final String currency;
}

/// Payflow Ltd from the boards. Replaced by the vendor's own record when the
/// portal is wired to Supabase.
final vendorIdentityProvider = Provider<VendorIdentity>(
  (ref) => const VendorIdentity(
    businessName: 'Payflow Ltd',
    shortName: 'Payflow',
    country: 'United Kingdom',
    currency: 'GBP',
  ),
);

/// Money formatting for the vendor's payout currency.
final moneyFormatProvider = Provider<MoneyFormat>((ref) => const MoneyFormat(locale: 'en_GB'));

/// Clock, overridable in tests (greeting, dates, deadlines).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
