import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

/// The signed-in staff member, shown at the foot of the side navigation.
class StaffUser {
  const StaffUser({required this.name, required this.role});

  final String name;

  /// "Inspector" or "Admin".
  final String role;
}

/// Sample staff member from the boards until sign-in is wired.
final staffUserProvider = Provider<StaffUser>((ref) => const StaffUser(name: 'Sam Okafor', role: 'Inspector'));

/// Countries Poolr runs in. The side navigation filters every page by one,
/// or by all of them (null).
enum AdminCountry {
  uk('UK', 'GBP'),
  us('US', 'USD');

  const AdminCountry(this.code, this.currency);

  final String code;
  final String currency;
}

/// The country filter at the top of the side navigation. null = All.
final countryFilterProvider = NotifierProvider<CountryFilter, AdminCountry?>(CountryFilter.new);

class CountryFilter extends Notifier<AdminCountry?> {
  @override
  AdminCountry? build() => null;

  void select(AdminCountry? country) => state = country;
}

/// Money formatting. Admin figures on the boards are in pounds.
final moneyFormatProvider = Provider<MoneyFormat>((ref) => const MoneyFormat(locale: 'en_GB'));

/// Clock, overridable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
