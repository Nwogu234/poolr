import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import 'data/backend.dart';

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

/// The vendor the portal is showing, from `my_vendors()`. Blank until it
/// has loaded (the router keeps the portal hidden until then).
final vendorIdentityProvider = Provider<VendorIdentity>((ref) {
  final v = ref.watch(currentVendorProvider);
  if (v == null) return const VendorIdentity(businessName: '', shortName: '', country: '', currency: 'GBP');
  return VendorIdentity(
    businessName: v.businessName,
    shortName: v.tradingName ?? shortBusinessName(v.businessName),
    country: countryName(v.countryCode),
    currency: v.currency,
  );
});

/// "Payflow Ltd" -> "Payflow", for greetings when there's no trading name.
String shortBusinessName(String name) =>
    name.replaceFirst(RegExp(r'\s+(ltd\.?|limited|plc|llc|inc\.?)$', caseSensitive: false), '').trim();

/// Country names as the sidebar footer shows them. Poolr launches in the UK
/// and the US; anything else shows its code.
String countryName(String code) => switch (code.toUpperCase()) {
  'GB' || 'UK' => 'United Kingdom',
  'US' => 'United States',
  'IE' => 'Ireland',
  _ => code.toUpperCase(),
};

/// Money formatting for the vendor's payout currency.
final moneyFormatProvider = Provider<MoneyFormat>((ref) => const MoneyFormat(locale: 'en_GB'));

/// Clock, overridable in tests (greeting, dates, deadlines).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
