/// Every vendor portal address in one place (see the vendor navigation map).
abstract final class Routes {
  /// Sign in: work email (not on the boards).
  static const signIn = '/sign-in';

  /// Sign in: the 6-digit email code (not on the boards).
  static const signInCode = '/sign-in/code';

  /// Signed in, looking up which vendor they belong to.
  static const checking = '/starting';

  /// Signed in but not in any vendor team (not on the boards).
  static const notVendor = '/not-a-vendor';

  /// V0. Sign up: business bank account (step 2 of 2).
  static const signUpBank = '/sell/bank';

  /// M1. Install to the phone home screen.
  static const install = '/install';

  /// V2. Dashboard.
  static const dashboard = '/dashboard';

  /// M2. Today (phone home tab).
  static const today = '/today';

  /// V3. Deals and pricing.
  static const deal = '/deal';

  /// V4. Pools and members.
  static const pools = '/pools';

  /// M3. One pool on a phone (reply in a pool).
  static String pool(String id) => '/pools/$id';

  /// V5. Payouts.
  static const payouts = '/payouts';

  /// V6. Inspections (draft report, right to reply).
  static const inspections = '/inspections';

  /// V7. Disputes.
  static const disputes = '/disputes';

  /// V1. Vetting status.
  static const vetting = '/vetting';

  /// V8. Settings and countries.
  static const settings = '/settings';
}
