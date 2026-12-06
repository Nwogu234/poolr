import '../models/notification_prefs.dart';

/// The member's notification preferences (`notification_prefs`, written
/// with `set_notification_pref`).
abstract interface class NotificationPrefsRepository {
  /// The member's saved rows; kinds without a row use the defaults.
  Future<List<NotificationPref>> prefs();

  /// Saves one kind. Throws [NotificationPrefException] with `WRONG_STATE`
  /// when turning off a money or security kind (always on).
  Future<void> setPref(String kind, {required bool push, required bool email});
}
