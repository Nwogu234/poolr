import 'package:poolr_supabase/poolr_supabase.dart';

/// `vendor-bank-account` on sample data: the account is accepted, payouts
/// pause for 3 days (C3) and Poolr's bank check is waiting.
void registerVerifyFixtures(FakePoolrApi api) {
  api.onInvoke('vendor-bank-account', (body) {
    final number = (body['account_number'] as String?) ?? '';
    return <String, dynamic>{
      'bank_name': 'Barclays',
      'last4': number.length >= 4 ? number.substring(number.length - 4) : number,
      'name_matches': true,
      'payouts_paused_until': '2026-12-08T19:00:00Z',
      'bank_check': {'status': 'needed'},
    };
  });
}
