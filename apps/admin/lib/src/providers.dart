import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import 'auth/admin_auth_repository.dart';
import 'auth/staff_session.dart';

/// The signed-in staff member, shown at the foot of the side navigation.
class StaffUser {
  const StaffUser({required this.id, required this.name, required this.role, required this.email});

  final String id;
  final String name;

  /// Where "Confirm it's you" codes go.
  final String email;

  /// "Inspector", "Admin" or "Finance".
  final String role;
}

/// The signed-in staff member. The router keeps anyone who is not signed in
/// as active staff away from the pages, so the empty fallback never shows.
final staffUserProvider = Provider<StaffUser>((ref) {
  final s = ref.watch(staffSessionProvider).value ?? ref.read(adminAuthRepositoryProvider).current;
  return StaffUser(id: s?.userId ?? '', name: s?.name ?? '', role: s?.role?.label ?? '', email: s?.email ?? '');
});

/// Who is signed in (null when nobody). Page data that is kept between
/// visits watches this, so signing out drops every cached figure and case.
final signedInIdProvider = Provider<String?>(
  (ref) => (ref.watch(staffSessionProvider).value ?? ref.read(adminAuthRepositoryProvider).current)?.userId,
);

/// The signed-in staff member's role, or null.
final staffRoleProvider = Provider<StaffRole?>((ref) {
  return (ref.watch(staffSessionProvider).value ?? ref.read(adminAuthRepositoryProvider).current)?.role;
});

/// Countries Poolr runs in. The side navigation filters every page by one,
/// or by all of them (null).
enum AdminCountry {
  uk('UK', 'GBP', 'GB'),
  us('US', 'USD', 'US');

  const AdminCountry(this.code, this.currency, this.dbCode);

  /// What staff see ('UK').
  final String code;
  final String currency;

  /// What the database and every RPC use: ISO 3166 ('GB').
  final String dbCode;
}

/// The database writes the UK as 'GB' (ISO); staff see 'UK'.
String displayCountryCode(String code) => code == 'GB' ? 'UK' : code;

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

/// Refunds and payout releases over this amount (minor units) need a
/// second admin's approval (C4, on from day one). Set on A7 Rules.
final secondApproverLimitProvider = Provider<int>((ref) => 50000);
