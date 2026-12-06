import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../../data/sample_backend.dart';

/// Payflow Ltd's `vendor_settings` answer in the sample data (board V8).
Map<String, Object?> sampleVendorSettingsJson() => {
  'business': {
    'name': 'Payflow Ltd',
    'trading_name': 'Payflow',
    'company_number': '12345678',
    'country_code': 'GB',
    'address': '12 Wellington St, Leeds LS1 4DL',
    'vat_number': 'GB 123 4567 89',
    'website': 'https://payflow.example.com',
    'companies_house_checked': true,
    'id_verified': true,
  },
  'products': [
    {
      'product_id': '5a1f0c3e-0000-4000-8000-0000000000a1',
      'name': 'Payflow Payroll',
      'kind': 'software',
      'deal_type': 'subscription',
      'regions': ['GB', 'IE'],
      'currencies': ['GBP', 'EUR'],
      'radius_km': null,
      'base_postcode': null,
    },
    {
      'product_id': '5a1f0c3e-0000-4000-8000-0000000000a2',
      'name': 'Payflow Pensions',
      'kind': 'software',
      'deal_type': 'subscription',
      'regions': ['GB'],
      'currencies': ['GBP'],
      'radius_km': null,
      'base_postcode': null,
    },
    {
      'product_id': '5a1f0c3e-0000-4000-8000-0000000000a3',
      'name': 'On-site payroll setup',
      'kind': 'local_service',
      'deal_type': 'one_off',
      'regions': ['GB'],
      'currencies': ['GBP'],
      // 30 miles.
      'radius_km': 48,
      'base_postcode': 'LS1',
    },
  ],
  'team': [
    {
      'user_id': sampleUser.userId,
      'full_name': 'Tom Reid',
      'role': 'owner',
      'can': ['everything'],
    },
    {
      'user_id': 'u_priya_payflow',
      'full_name': 'Priya Shah',
      'role': 'support',
      'can': ['pools', 'disputes'],
    },
    {
      'user_id': 'u_ben_payflow',
      'full_name': 'Ben Cole',
      'role': 'finance',
      'can': ['payouts', 'invoices'],
    },
  ],
  'invites': <Object?>[],
  'bank': {'bank_name': 'Barclays', 'last4': '4471'},
};

/// Board V8 on sample data: `vendor_settings`, Tom's `notification_prefs`
/// (Payout sent switched off), `set_notification_pref`, and
/// `invite_vendor_teammate`, which asks to confirm it's you the first time
/// as the backend does without a recent sign-in.
void registerSettingsFixtures(FakePoolrApi api) {
  api
    ..onRpc('vendor_settings', (_) => sampleVendorSettingsJson())
    ..table('notification_prefs', [
      {'user_id': sampleUser.userId, 'kind': 'payout.paid', 'push': false, 'email': false},
    ])
    ..onRpc('set_notification_pref', (_) => {'ok': true});
  var confirmed = false;
  api.onRpc('invite_vendor_teammate', (_) {
    if (!confirmed) {
      confirmed = true;
      throw const ReauthRequiredException();
    }
    return {'invite_id': '9c2e4b1a-0000-4000-8000-00000000171e'};
  });
}
