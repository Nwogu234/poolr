/// Who is signed in.
class PoolrSession {
  const PoolrSession({required this.userId, required this.email, this.signedInAt});

  final String userId;
  final String email;

  /// When the user last proved who they are (password or email code), from
  /// the session's `amr` claim. Token refreshes don't move it. Staff
  /// sessions end 12 hours after this; null if unknown.
  final DateTime? signedInAt;
}

/// Email-code sign-in (onboarding O2/O3, the vendor and admin portals) and
/// the C5 "Confirm it's you" step.
abstract interface class AuthRepository {
  PoolrSession? get current;

  /// Emits on sign-in, sign-out and token refresh (with the current value
  /// first).
  Stream<PoolrSession?> sessions();

  /// Sends a 6-digit code. With [shouldCreateUser] false an unknown email
  /// gets no account (sign-in only); the call still succeeds so it never
  /// reveals whether the email has an account.
  Future<void> signInWithOtp(String email, {bool shouldCreateUser = true});

  /// Checks the code. Throws `PoolrRpcException('AUTH')` for a wrong or
  /// expired code.
  Future<PoolrSession> verifyOtp(String email, String code);

  /// Admin portal step 1 (password). Step 2 is [sendReauthCode] and
  /// [confirmReauthCode] (an email code to the same account).
  Future<PoolrSession> signInWithPassword(String email, String password);

  Future<void> signOut();

  /// C5: sends a fresh code to the signed-in user's own email.
  Future<void> sendReauthCode();

  /// C5: checks that code. Succeeds only if the new session is for the
  /// same user, so the backend sees a fresh sign-in for them.
  Future<void> confirmReauthCode(String code);
}
