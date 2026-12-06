import 'package:meta/meta.dart';

/// One row of `notification_prefs`: whether a notification kind is pushed
/// and emailed. Kinds without a row use the backend defaults (push on;
/// email on except pool chatter).
@immutable
class NotificationPref {
  const NotificationPref({required this.kind, required this.push, required this.email});

  /// Notification kind, e.g. `pool.kicked_off`.
  final String kind;
  final bool push;
  final bool email;

  /// The board shows one switch per topic: on while either channel is on.
  bool get on => push || email;

  @override
  bool operator ==(Object other) =>
      other is NotificationPref && other.kind == kind && other.push == push && other.email == email;

  @override
  int get hashCode => Object.hash(kind, push, email);
}

/// The switches on the Notifications board, each with the notification
/// kind it controls. Kinds marked "proposed" are not sent by the backend
/// yet (see the screen's contract notes).
enum NotificationTopic {
  /// "Pool started": `pool.kicked_off`.
  poolStarted('pool.kicked_off'),

  /// "Someone joined, and your price dropped": `pool.price_changed`.
  someoneJoined('pool.price_changed'),

  /// "Vendor grade changed" (proposed kind).
  gradeChanged('pool.grade_changed'),

  /// "New comments in your pools" (proposed kind).
  newComments('pool.comment'),

  /// "Freebies and new vendors", weekly round-up (proposed kind).
  freebies('resource.weekly_roundup'),

  /// "Events near you" (proposed kind).
  eventsNearYou('resource.event_nearby'),

  /// "Sponsored offers" (proposed kind).
  sponsored('resource.sponsored');

  const NotificationTopic(this.kind);

  final String kind;
}

/// A `set_notification_pref` failure, carrying the backend error code.
class NotificationPrefException implements Exception {
  const NotificationPrefException(this.code);

  final String code;

  /// Money and security messages are always on.
  static const wrongState = 'WRONG_STATE';

  @override
  String toString() => 'NotificationPrefException($code)';
}
