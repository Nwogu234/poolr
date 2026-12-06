import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    required this.countryCode,
    required this.countryName,
    required this.currency,
    required this.products,
    required this.team,
    required this.notifications,
    required this.bankName,
    required this.bankLast4,
    required this.ownerEmail,
  });

  final String businessName;
  final String companyNumber;
  final String address;
  final String vatNumber;
  final String countryCode;
  final String countryName;
  final String currency;
  final List<SettingsProduct> products;
  final List<SettingsTeamMember> team;
  final List<SettingsNotification> notifications;
  final String bankName;

  /// Only the last four digits are ever held or shown.
  final String bankLast4;

  /// Where the "Confirm it's you" code goes.
  final String ownerEmail;
}

const sampleVendorSettings = VendorSettings(
  businessName: 'Payflow Ltd',
  companyNumber: '12345678',
  address: '12 Wellington St, Leeds LS1 4DL',
  vatNumber: 'GB 123 4567 89',
  countryCode: 'GB',
  countryName: 'United Kingdom',
  currency: 'GBP',
  products: [
    SettingsProduct(
      id: 'payflow-payroll',
      name: 'Payflow Payroll',
      kind: 'software',
      countries: [SellCountry.gb, SellCountry.ie],
      reach: ['UK', 'Ireland'],
      prices: '£ and €',
    ),
    SettingsProduct(
      id: 'payflow-pensions',
      name: 'Payflow Pensions',
      kind: 'software',
      countries: [SellCountry.gb],
      reach: ['UK only (UK pensions law)'],
      prices: '£',
    ),
    SettingsProduct(
      id: 'onsite-payroll-setup',
      name: 'On-site payroll setup',
      kind: 'local_service',
      countries: [],
      reach: ['Within 30 miles of Leeds LS1'],
      prices: '£',
    ),
  ],
  team: [
    SettingsTeamMember(name: 'Tom Reid', role: 'owner', access: 'Everything'),
    SettingsTeamMember(name: 'Priya Shah', role: 'support', access: 'Pools, disputes'),
    SettingsTeamMember(name: 'Ben Cole', role: 'finance', access: 'Payouts, invoices'),
  ],
  notifications: [
    SettingsNotification(key: 'pool_question', label: 'New question in a pool', on: true),
    SettingsNotification(key: 'dispute_opened', label: 'Dispute opened', on: true, locked: true),
    SettingsNotification(key: 'pool_start_number', label: 'Pool reaches its start number', on: true),
    SettingsNotification(key: 'payout_sent', label: 'Payout sent', on: false),
  ],
  bankName: 'Barclays',
  bankLast4: '4471',
  ownerEmail: 'tom@payflow.co.uk',
);

/// The vendor's settings (sample data until the backend is wired).
final vendorSettingsProvider = Provider<VendorSettings>((ref) => sampleVendorSettings);
