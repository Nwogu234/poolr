import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/backend.dart';
import 'settings_repository.dart';

/// A country a product can be sold in, drawn as a small flag.
enum SellCountry { gb, ie }

/// One product row in "Where you're registered, and where you sell".
class SettingsProduct {
  const SettingsProduct({
    required this.id,
    required this.name,
    required this.kind,
    required this.countries,
    required this.reach,
    required this.prices,
  });

  final String id;
  final String name;

  /// `software` or `local_service` (products.kind).
  final String kind;

  /// Flags shown before the reach text, one per country, in order.
  final List<SellCountry> countries;

  /// The "Who can see and join" text after the flags, split per country
  /// ("UK", "Ireland") or a single line ("UK only (UK pensions law)").
  final List<String> reach;

  /// The currency symbols the product is priced in ("£ and €").
  final String prices;

  String get kindLabel => kind == 'software' ? 'Software' : 'Local service';
}

/// One person on the vendor team (vendor_members).
class SettingsTeamMember {
  const SettingsTeamMember({required this.name, required this.role, required this.access});

  final String name;

  /// owner / support / finance.
  final String role;

  /// What the role can see, as the board words it.
  final String access;

  String get roleLabel => '${role[0].toUpperCase()}${role.substring(1)}';
}

/// One notification row. [locked] rows are always on (disputes).
class SettingsNotification {
  const SettingsNotification({required this.key, required this.label, required this.on, this.locked = false});

  /// The notification kind (`notifications.kind`, `set_notification_pref`'s `p_kind`).
  final String key;
  final String label;
  final bool on;
  final bool locked;
}

/// Everything on board V8, Settings and countries.
class VendorSettings {
  const VendorSettings({
    required this.businessName,
    required this.companyNumber,
    required this.address,
    required this.vatNumber,
    required this.companiesHouseChecked,
    required this.idVerified,
    required this.countryCode,
    required this.countryName,
    required this.currency,
    required this.products,
    required this.team,
    required this.notifications,
    required this.bankName,
    required this.bankLast4,
    required this.ownerEmail,
    this.canInvite = true,
  });

  final String businessName;
  final String companyNumber;

  /// Null when the vendor has not given one yet.
  final String? address;
  final String? vatNumber;
  final bool companiesHouseChecked;
  final bool idVerified;
  final String countryCode;
  final String countryName;
  final String currency;
  final List<SettingsProduct> products;
  final List<SettingsTeamMember> team;
  final List<SettingsNotification> notifications;

  /// Null for the support role (owner and finance only), or before a
  /// bank account is added: the bank line is then hidden.
  final String? bankName;

  /// Only the last four digits are ever held or shown.
  final String? bankLast4;

  /// Where the "Confirm it's you" code goes (the signed-in person).
  final String ownerEmail;

  /// Only the owner can invite teammates.
  final bool canInvite;

  bool get hasBank => bankName != null && bankLast4 != null;
}

/// The vendor's settings, from `vendor_settings` and the signed-in
/// person's `notification_prefs`.
final vendorSettingsProvider = FutureProvider<VendorSettings>((ref) async {
  final vendor = ref.watch(currentVendorProvider);
  final userId = ref.watch(signedInUserIdProvider);
  if (vendor == null || userId == null) throw StateError('No vendor selected');
  final email = ref.read(sessionProvider)?.email ?? '';
  return SettingsRepository(ref.watch(poolrApiProvider)).load(vendor, userId: userId, email: email);
});
