import 'package:poolr_supabase/poolr_supabase.dart';

/// `vendor_bank_check_status` for Payflow: Poolr has confirmed the Barclays
/// account ending 4471. Tests pass another [status] (needed, no_match ...).
void registerBankCheckFixtures(FakePoolrApi api, {String status = 'match'}) {
  api.onRpc('vendor_bank_check_status', (_) => bankCheckJson(status));
}

/// Contract-shaped `vendor_bank_check_status()` with [status].
Map<String, Object?> bankCheckJson(String status) => {
  'status': status,
  'checked_at': status == 'match' || status == 'close_match' || status == 'no_match' || status == 'unavailable'
      ? '2026-11-20T10:00:00Z'
      : null,
  'number_on_file': status == 'needed',
  'bank_name': status == 'no_bank' ? null : 'Barclays',
  'last4': status == 'no_bank' ? null : '4471',
  'holder_name': status == 'no_bank' ? null : 'Payflow Ltd',
  'payouts_paused_until': null,
};
