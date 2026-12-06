import 'package:poolr_supabase/poolr_supabase.dart';

/// `stripe-dashboard-link` on sample data: a sample link to the vendor's
/// Stripe payouts page. The new account number itself is confirmed by
/// `vendor-bank-account` (see verify_fixtures.dart). The shape is still to
/// be confirmed (see SettingsRepository.stripeDashboardLink).
void registerBankChangeFixtures(FakePoolrApi api) {
  api.onInvoke('stripe-dashboard-link', (_) => {'url': 'https://connect.stripe.com/express/sample'});
}
