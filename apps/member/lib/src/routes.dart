/// Route paths, named after the boards they show.
abstract final class Routes {
  static const welcome = '/welcome'; // O1
  static const createAccount = '/signup'; // O2
  static const emailCode = '/signup/code'; // O3
  static const business = '/signup/business'; // O4
  static const interests = '/signup/interests'; // O5
  static const choices = '/signup/choices'; // O6
  static const done = '/signup/done'; // O7
  static const signIn = '/signin'; // O8

  static const deals = '/'; // 2
  static const resources = '/resources'; // 11
  static const pools = '/pools'; // 8

  /// Deal page (3), lifetime deal or full pool (4c), by deal id.
  static String deal(String id) => '/deal/$id';

  /// Vendor profile (4, or 4b before the first inspection).
  static String vendor(String id) => '/vendor/$id';

  /// Latest inspection report (5).
  static String report(String vendorId) => '/vendor/$vendorId/report';

  static const inbox = '/inbox'; // 2b

  /// Pool page (9).
  static String pool(String poolId) => '/pools/$poolId';

  /// "You're in" (7), right after joining.
  static String joined(String poolId) => '/pools/$poolId/joined';

  /// Pool comments (9f).
  static String comments(String poolId) => '/pools/$poolId/comments';

  /// Leave a pool (9e).
  static String leave(String poolId) => '/pools/$poolId/leave';

  static const start = '/start'; // 10

  /// Connect pool, for a vendor not on Poolr.
  static String connect(String id) => '/connect/$id';

  static const pro = '/pro'; // Poolr Pro

  /// Invite link (board 1), e.g. /p/payflow-bright-dental.
  static String invite(String slug) => '/p/$slug';

  /// Web sign-up from an invite (board 1b).
  static String inviteJoin(String slug) => '/p/$slug/join';

  /// Email code on the web sign-up path.
  static String inviteCode(String slug) => '/p/$slug/code';

  static const account = '/account'; // 12
  static const businessTeam = '/account/business';
  static const privacy = '/account/privacy';
  static const standing = '/account/standing';
  static const notificationSettings = '/account/notifications';
  static const paymentMethods = '/account/cards';
  static const addCard = '/account/cards/add';
  static const billing = '/account/billing';
  static const disputes = '/account/disputes';

  /// Report a problem with a pool.
  static String reportProblem(String poolId) => '/pools/$poolId/problem';

  /// Feedback on a pool's vendor (no board yet).
  static String feedback(String poolId) => '/pools/$poolId/feedback';

  /// Join the next pool when a deal's pool is full.
  static String nextPool(String dealId) => '/deal/$dealId/next';

  /// Signed in, but the account couldn't be read (off-canvas: "Try again").
  static const loadFailed = '/load-failed';
}
