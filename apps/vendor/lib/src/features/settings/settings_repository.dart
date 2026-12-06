import 'package:poolr_supabase/poolr_supabase.dart';

import '../../data/backend.dart';
import 'settings_data.dart';

/// The notification rows on board V8, in board order: (kind, label, locked).
///
/// TODO(contract): the backend does not send `pool.question`,
/// `pool.start_reached` or `payout.sent` yet (it sends `payout.scheduled`),
/// so these kinds are the portal's names until it does.
/// `dispute.opened` is locked here only; `set_notification_pref` refuses
/// (WRONG_STATE) for money and security kinds, not for disputes.
const settingsNotificationKinds = [
  ('pool.question', 'New question in a pool', false),
  ('dispute.opened', 'Dispute opened', true),
  ('pool.start_reached', 'Pool reaches its start number', false),
  ('payout.sent', 'Payout sent', false),
];

/// Reads and writes for board V8 (Settings and countries).
class SettingsRepository {
  const SettingsRepository(this._api);

  final PoolrApi _api;

  /// `vendor_settings(p_vendor_id)` plus the signed-in person's own
  /// `notification_prefs` rows.
  Future<VendorSettings> load(VendorMembership vendor, {required String userId, required String email}) async {
    final json = await _api.rpc<Map<String, dynamic>>('vendor_settings', params: {'p_vendor_id': vendor.vendorId});
    final prefs = await _api.select(
      'notification_prefs',
      columns: const ['kind', 'push', 'email'],
      eq: {'user_id': userId},
    );
    return mapVendorSettings(json, prefs: prefs, vendor: vendor, email: email);
  }

  /// `set_notification_pref`: one box sets push and email together.
  Future<void> setNotificationPref(String kind, {required bool on}) =>
      _api.rpc<Object?>('set_notification_pref', params: {'p_kind': kind, 'p_push': on, 'p_email': on});

  /// `invite_vendor_teammate` (owner only; answers REAUTH_REQUIRED without
  /// a recent sign-in, so call it through `withReauth`).
  Future<void> inviteTeammate(String vendorId, {required String email, required String role}) => _api.rpc<Object?>(
    'invite_vendor_teammate',
    params: {'p_vendor_id': vendorId, 'p_email': email.trim(), 'p_role': role},
  );

  /// Edge function `stripe-dashboard-link`: a single-use link to the
  /// vendor's own Stripe payouts page, where the bank account is changed.
  /// Needs a recent sign-in, so call it through `withReauth`. Null when the
  /// answer has no link. The caller checks the link before opening it.
  // TODO(contract): stripe-dashboard-link shape to confirm with Backend
  Future<String?> stripeDashboardLink(String vendorId) async {
    final res = await _api.invoke<Object?>('stripe-dashboard-link', body: {'vendor_id': vendorId});
    return res is Map ? _str(res['url']) : null;
  }
}

Map<String, dynamic> _map(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};
List<Object?> _list(Object? v) => v is List ? v : const [];
String? _str(Object? v) => (v is String && v.trim().isNotEmpty) ? v : null;

const _countryNames = {'GB': 'United Kingdom', 'IE': 'Ireland'};
const _regionNames = {'GB': 'UK', 'IE': 'Ireland'};
const _currencySymbols = {'GBP': '£', 'EUR': '€', 'USD': r'$'};
const _canLabels = {
  'everything': 'Everything',
  'pools': 'Pools',
  'comments': 'Comments',
  'disputes': 'Disputes',
  'payouts': 'Payouts',
  'invoices': 'Invoices',
};

SellCountry? _flag(String code) => switch (code) {
  'GB' => SellCountry.gb,
  'IE' => SellCountry.ie,
  _ => null,
};

/// Maps `vendor_settings` JSON (and `notification_prefs` rows) into the
/// board's view model.
VendorSettings mapVendorSettings(
  Map<String, dynamic> json, {
  required List<Map<String, Object?>> prefs,
  required VendorMembership vendor,
  required String email,
}) {
  final business = _map(json['business']);
  final countryCode = _str(business['country_code']) ?? vendor.countryCode;
  final bank = json['bank'] == null ? null : _map(json['bank']);

  final prefByKind = {for (final p in prefs) p['kind']: p};
  return VendorSettings(
    businessName: _str(business['name']) ?? vendor.businessName,
    companyNumber: _str(business['company_number']) ?? '',
    address: _str(business['address']),
    vatNumber: _str(business['vat_number']),
    companiesHouseChecked: business['companies_house_checked'] == true,
    idVerified: business['id_verified'] == true,
    countryCode: countryCode,
    countryName: _countryNames[countryCode] ?? countryCode,
    currency: vendor.currency,
    products: [for (final p in _list(json['products'])) _product(_map(p), countryCode)],
    team: [for (final m in _list(json['team'])) _member(_map(m))],
    notifications: [
      for (final (kind, label, locked) in settingsNotificationKinds)
        SettingsNotification(
          key: kind,
          label: label,
          locked: locked,
          // No row means the default: push is on for everything.
          on: switch (prefByKind[kind]) {
            null => true,
            final p => p['push'] == true || p['email'] == true,
          },
        ),
    ],
    bankName: bank == null ? null : _str(bank['bank_name']),
    bankLast4: bank == null ? null : _last4(bank['last4']),
    ownerEmail: email,
    canInvite: vendor.role == 'owner',
  );
}

/// Never more than the last four digits, whatever comes back.
String? _last4(Object? v) {
  final digits = (v is String ? v : '').replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return null;
  return digits.length <= 4 ? digits : digits.substring(digits.length - 4);
}

SettingsProduct _product(Map<String, dynamic> p, String homeCountry) {
  final kind = _str(p['kind']) ?? 'software';
  final regions = [for (final r in _list(p['regions'])) ?_str(r)];
  final known = [
    for (final r in regions)
      if (_flag(r) != null) r,
  ];
  final unknown = [
    for (final r in regions)
      if (_flag(r) == null) r,
  ];
  final currencies = [for (final c in _list(p['currencies'])) ?_str(c)];
  final radiusKm = p['radius_km'];

  final List<SellCountry> countries;
  final List<String> reach;
  if (kind == 'local_service' && radiusKm is num) {
    final postcode = _str(p['base_postcode']);
    final distance = homeCountry == 'GB' ? '${(radiusKm / 1.609344).round()} miles' : '${radiusKm.round()} km';
    countries = const [];
    reach = [postcode == null ? 'Within $distance of your address' : 'Within $distance of $postcode'];
  } else {
    // Flags first, in order, so each flag sits before its own name.
    countries = [for (final r in known) _flag(r)!];
    final names = [
      for (final r in [...known, ...unknown]) _regionNames[r] ?? r,
    ];
    // TODO(contract): the reason a product is sold in one country only
    // (the board's "(UK pensions law)") has no field yet.
    reach = names.length == 1 ? ['${names.single} only'] : names;
  }

  final symbols = [for (final c in currencies) _currencySymbols[c] ?? c];
  final prices = switch (symbols.length) {
    0 => '',
    1 => symbols.single,
    _ => '${symbols.sublist(0, symbols.length - 1).join(', ')} and ${symbols.last}',
  };

  return SettingsProduct(
    id: _str(p['product_id']) ?? '',
    name: _str(p['name']) ?? '',
    kind: kind,
    countries: countries,
    reach: reach,
    prices: prices,
  );
}

SettingsTeamMember _member(Map<String, dynamic> m) {
  final can = [for (final c in _list(m['can'])) ?_str(c)];
  final words = [for (final c in can) (_canLabels[c] ?? c).toLowerCase()];
  final access = words.isEmpty
      ? ''
      : '${words.first[0].toUpperCase()}${words.first.substring(1)}'
            '${words.length > 1 ? ', ${words.sublist(1).join(', ')}' : ''}';
  final role = _str(m['role']) ?? 'support';
  return SettingsTeamMember(name: _str(m['full_name']) ?? 'No name yet', role: role, access: access);
}
