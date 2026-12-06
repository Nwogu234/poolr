import '../models/notification_prefs.dart';
import '../repositories/notification_prefs_repository.dart';

/// In-memory preferences matching the Notifications board: new comments and
/// events near you are off, everything else on.
class MockNotificationPrefsRepository implements NotificationPrefsRepository {
  MockNotificationPrefsRepository({List<NotificationPref>? prefs})
    : _prefs = {for (final p in prefs ?? boardPrefs) p.kind: p};

  /// The board's starting state.
  static final boardPrefs = [
    NotificationPref(kind: NotificationTopic.newComments.kind, push: false, email: false),
    NotificationPref(kind: NotificationTopic.eventsNearYou.kind, push: false, email: false),
  ];

  // Same split as the backend's private.notification_category: money and
  // account (security) kinds cannot be turned off.
  static final _alwaysOn = RegExp(r'^(charge|payment|card|refund|billing|seat\.leaver|security|account|team)');

  final Map<String, NotificationPref> _prefs;

  @override
  Future<List<NotificationPref>> prefs() async => _prefs.values.toList();

  @override
  Future<void> setPref(String kind, {required bool push, required bool email}) async {
    if (_alwaysOn.hasMatch(kind) && !(push && email)) {
      throw const NotificationPrefException(NotificationPrefException.wrongState);
    }
    _prefs[kind] = NotificationPref(kind: kind, push: push, email: email);
  }
}
