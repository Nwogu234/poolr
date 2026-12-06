import '../models/privacy.dart';

/// Privacy and security settings and the member's own data.
abstract interface class PrivacyRepository {
  /// Face ID / fingerprint app unlock on this device. Read from the device,
  /// never from the server.
  Future<AppUnlock> appUnlock();

  /// Devices the member is signed in on (recorded by `register_device`).
  Future<List<SignedInDevice>> devices();

  /// Show initials instead of the business name in pools.
  Future<bool> showInitials();

  Future<void> setShowInitials(bool value);

  /// `export_my_data`: returns a short-lived signed download link.
  /// May throw REAUTH_REQUIRED; callers wrap it in withReauth (C5).
  Future<Uri> exportMyData();
}
