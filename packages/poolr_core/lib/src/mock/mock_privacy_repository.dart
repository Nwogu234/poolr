import '../models/privacy.dart';
import '../repositories/privacy_repository.dart';
import '../repositories/reauth_required.dart';

/// Board "Privacy and security" sample content.
abstract final class PrivacySampleData {
  static final appUnlock = AppUnlock(enabled: true, deviceLabel: 'iPhone', addedAt: DateTime(2026, 12, 3));

  static final devices = [
    SignedInDevice(id: 'd_iphone', label: 'iPhone', lastSeenAt: DateTime(2026, 12, 6, 19), isThisDevice: true),
    SignedInDevice(id: 'd_macbook', label: 'MacBook', lastSeenAt: DateTime(2026, 12, 4, 9, 30)),
  ];

  /// Mock signed link; the real one comes from storage and expires quickly.
  static final exportLink = Uri.parse(
    'https://ubaonghkqrjhpcqsnzfu.supabase.co/storage/v1/object/sign/exports/u_aisha/poolr-data.zip?token=mock',
  );
}

class MockPrivacyRepository implements PrivacyRepository {
  /// [reauthOnExport] makes the first export fail with REAUTH_REQUIRED, as
  /// the server does when the last sign-in is not recent (C5).
  MockPrivacyRepository({
    AppUnlock? appUnlock,
    this._showInitials = false,
    this.reauthOnExport = false,
    Uri? exportLink,
  }) : _appUnlock = appUnlock ?? PrivacySampleData.appUnlock,
       _exportLink = exportLink ?? PrivacySampleData.exportLink;

  final Uri _exportLink;

  final AppUnlock _appUnlock;
  bool _showInitials;
  bool reauthOnExport;
  int exportCalls = 0;

  @override
  Future<AppUnlock> appUnlock() async => _appUnlock;

  @override
  Future<List<SignedInDevice>> devices() async => PrivacySampleData.devices;

  @override
  Future<bool> showInitials() async => _showInitials;

  @override
  Future<void> setShowInitials(bool value) async => _showInitials = value;

  @override
  Future<Uri> exportMyData() async {
    exportCalls++;
    if (reauthOnExport) {
      reauthOnExport = false;
      throw const ReauthRequiredException();
    }
    return _exportLink;
  }
}
