/// Paths of the admin portal, one per board on the admin page of the canvas.
abstract final class Routes {
  /// A1. Risk queue.
  static const queue = '/';

  /// A2. Vetting review.
  static const vetting = '/vetting';

  /// A3. Inspection sign-off.
  static const inspections = '/inspections';

  /// A4. Dispute decision.
  static const disputes = '/disputes';

  /// A5. Vendors and categories.
  static const vendors = '/vendors';

  /// A6. Resources feed.
  static const resources = '/resources';

  /// A7. Rules and countries (admins only).
  static const rules = '/rules';

  /// Staff sign-in: password, then email code.
  static const signIn = '/sign-in';

  /// Signed in, but not active Poolr staff.
  static const noAccess = '/no-access';
}
