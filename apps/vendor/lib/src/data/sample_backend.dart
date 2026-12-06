import 'package:poolr_supabase/poolr_supabase.dart';

import '../features/dashboard/dashboard_fixtures.dart';
import '../features/deal/deal_fixtures.dart';
import '../features/disputes/disputes_fixtures.dart';
import '../features/inspections/inspection_fixtures.dart';
import '../features/payouts/bank_check_fixtures.dart';
import '../features/payouts/payouts_fixtures.dart';
import '../features/pools/pools_fixtures.dart';
import '../features/settings/settings_bank_change_fixtures.dart';
import '../features/settings/settings_fixtures.dart';
import '../features/verify/verify_fixtures.dart';
import '../features/vetting/test_login_fixtures.dart';
import '../features/vetting/vetting_fixtures.dart';

/// Payflow Ltd's vendor id in the sample data.
const sampleVendorId = '7b3d1c2e-0000-4000-8000-00000000f10e';

/// The signed-in person in the sample data (the Settings owner).
const sampleUser = PoolrSession(userId: 'u_tom_payflow', email: 'tom@payflow.example.com');

/// The portal on sample data: what runs when no Supabase keys are given
/// (local runs, screenshots, tests). Each screen adds its own contract-shaped
/// answers in `register<Screen>Fixtures`, so screens don't edit one file.
({FakePoolrApi api, FakeAuthRepository auth}) sampleBackend({bool signedIn = true}) {
  final api = FakePoolrApi();
  registerSignInFixtures(api);
  // Deals answers vendor_pools and vendor_dashboard too; the Pools and
  // Dashboard fixtures (the fuller ones) are registered after it and win.
  registerDealFixtures(api);
  registerVettingFixtures(api);
  registerTestLoginFixtures(api);
  registerDashboardFixtures(api);
  registerPayoutsFixtures(api);
  // Payouts, Settings and Vetting all read the bank check.
  registerBankCheckFixtures(api);
  // Pools answers confirm_setup for its own seats and Payouts' too.
  registerPoolsFixtures(api);
  registerInspectionFixtures(api);
  registerDisputesFixtures(api);
  registerSettingsFixtures(api);
  registerVerifyFixtures(api);
  // Settings' bank change: the Stripe payouts page link. The new number is
  // confirmed by the Verify fixtures' vendor-bank-account.
  registerBankChangeFixtures(api);
  return (api: api, auth: FakeAuthRepository(signedIn: signedIn ? sampleUser : null));
}

/// `my_vendors()`: Payflow Ltd, with the signed-in person as owner.
void registerSignInFixtures(FakePoolrApi api) {
  api.onRpc(
    'my_vendors',
    (_) => [
      {
        'vendor_id': sampleVendorId,
        'business_name': 'Payflow Ltd',
        'trading_name': 'Payflow',
        'country_code': 'GB',
        'currency': 'GBP',
        'status': 'approved',
        'role': 'owner',
      },
    ],
  );
}
