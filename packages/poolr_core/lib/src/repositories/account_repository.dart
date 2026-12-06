import '../models/account.dart';

/// Sign-in and onboarding. Supabase Auth with a 6-digit email code, Apple
/// or Google; no passwords. Profile and business are created by RPCs.
abstract interface class AccountRepository {
  /// The signed-in user, or null. Emits on every change.
  Stream<AppUser?> watchUser();

  AppUser? get currentUser;

  /// Emails a 6-digit code. [createUser] is false on the sign-in screen,
  /// so a typo can't create a second account.
  Future<void> sendEmailCode(String email, {required bool createUser});

  /// Throws [AuthCodeException] if the code is wrong or expired.
  Future<AppUser> verifyEmailCode(String email, String code);

  Future<AppUser> signInWithApple();

  Future<AppUser> signInWithGoogle();

  Future<void> signOut();

  /// Business register search by name or company number.
  Future<List<CompanyMatch>> searchCompanies(String query);

  /// `complete_profile` then `create_business`.
  Future<AppUser> createBusiness({
    required String fullName,
    required CompanyMatch company,
    required SizeBand size,
    required String countryCode,
  });

  Future<List<Category>> categories();

  /// `set_interests`.
  Future<void> setInterests(Set<String> categoryIds);
}

class AuthCodeException implements Exception {
  const AuthCodeException(this.reason);

  final String reason;

  @override
  String toString() => 'AuthCodeException: $reason';
}
