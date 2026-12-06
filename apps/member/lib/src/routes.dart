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

  /// Invite link (board 1), e.g. /p/payflow-bright-dental.
  static String invite(String slug) => '/p/$slug';

  /// Web sign-up from an invite (board 1b).
  static String inviteJoin(String slug) => '/p/$slug/join';

  /// Email code on the web sign-up path.
  static String inviteCode(String slug) => '/p/$slug/code';
}
