import 'package:poolr_supabase/poolr_supabase.dart';

import '../payouts/bank_check_fixtures.dart';
import '../settings/settings_fixtures.dart';

/// `vendor-bank-account` on sample data: the account is accepted, payouts
/// pause for 3 days (C3) and Poolr's bank check is waiting.
///
/// Without a `bank_token` it is the bank change on Settings (the new account
/// was added on Stripe's payouts page): Settings and Payouts then show the
/// new last 4 and "Waiting for Poolr's bank check".
void registerVerifyFixtures(FakePoolrApi api) {
  api.onInvoke('vendor-bank-account', (body) {
    final number = (body['account_number'] as String?) ?? '';
    final last4 = number.length >= 4 ? number.substring(number.length - 4) : number;
    if (body['bank_token'] == null) {
      registerBankCheckFixtures(api, status: 'needed');
      api.onRpc(
        'vendor_settings',
        (_) => {
          ...sampleVendorSettingsJson(),
          'bank': {'bank_name': 'Barclays', 'last4': last4},
        },
      );
    }
    return <String, dynamic>{
      'bank_name': 'Barclays',
      'last4': last4,
      'name_matches': true,
      'payouts_paused_until': '2026-12-08T19:00:00Z',
      'bank_check': {'status': 'needed'},
    };
  });
}
