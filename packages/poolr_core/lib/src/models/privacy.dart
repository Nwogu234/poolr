import 'package:meta/meta.dart';

/// Opening the app with Face ID or a fingerprint. This is an optional app
/// unlock on this device only (the OS keychain plus the device's own
/// biometrics). It is never sent to Poolr and is never an identity check:
/// sensitive actions still confirm with an email code (C5).
@immutable
class AppUnlock {
  const AppUnlock({required this.enabled, this.deviceLabel, this.addedAt});

  final bool enabled;

  /// "iPhone": the kind of device the unlock was turned on for.
  final String? deviceLabel;
  final DateTime? addedAt;
}

/// A device the member is signed in on, as `register_device` records it
/// (`p_device_id` stable per install, `p_label`).
@immutable
class SignedInDevice {
  const SignedInDevice({required this.id, required this.label, required this.lastSeenAt, this.isThisDevice = false});

  final String id;

  /// "iPhone", "MacBook".
  final String label;
  final DateTime lastSeenAt;
  final bool isThisDevice;
}
