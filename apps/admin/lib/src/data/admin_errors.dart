import 'admin_api.dart';

/// Plain words for the contract's error codes, as staff see them.
String adminErrorMessage(Object error) {
  if (error is! AdminApiException) return 'Something went wrong. Try again.';
  return switch (error.code) {
    'NOT_ALLOWED' => error.message ?? "You can't do this with your role, or your session has ended.",
    'SECOND_ADMIN_REQUIRED' => 'Someone else must approve this.',
    'RATE_LIMITED' => "You've reached the limit of 20 money decisions an hour. Try again later.",
    'REAUTH_REQUIRED' => "Confirm it's you to make this change.",
    'WRONG_STATE' => 'This has changed since you opened it. Refresh and try again.',
    'NOT_FOUND' => 'This no longer exists.',
    'INVALID_INPUT' => error.message ?? 'Check the values and try again.',
    _ => error.message ?? 'Something went wrong. Try again.',
  };
}
