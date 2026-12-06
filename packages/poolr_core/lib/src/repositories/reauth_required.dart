/// C5. The backend refused a sensitive action (card add/remove, invoice
/// email, team invites and removals, payout bank, data export, account
/// delete) because the session is not fresh enough: error code
/// `REAUTH_REQUIRED` in the API contract.
///
/// Repositories throw this (mapping the backend's error code with
/// [ReauthRequiredException.fromCode]) so the app can detect it by type, not
/// by searching error text. The app answers with the "Confirm it's you"
/// email-code step and retries the action once.
class ReauthRequiredException implements Exception {
  const ReauthRequiredException();

  /// The error code the RPCs and edge functions return.
  static const code = 'REAUTH_REQUIRED';

  /// The exception for a backend error [errorCode], or null if it is any
  /// other code. Exact match only.
  static ReauthRequiredException? fromCode(String? errorCode) =>
      errorCode == code ? const ReauthRequiredException() : null;

  @override
  String toString() => 'ReauthRequiredException: $code';
}
