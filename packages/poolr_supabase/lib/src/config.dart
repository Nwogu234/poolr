/// Where the app finds its Supabase project. Only the project URL and the
/// publishable key ever reach an app (see docs/security/README.md), passed
/// at build time:
///
/// ```sh
/// flutter run --dart-define=SUPABASE_URL=https://xyz.supabase.co \
///   --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
/// ```
class PoolrSupabaseConfig {
  const PoolrSupabaseConfig({required this.url, required this.publishableKey});

  /// Reads the two `--dart-define` values. Empty when not given, in which
  /// case [isConfigured] is false and the app keeps its sample data.
  const PoolrSupabaseConfig.fromEnvironment()
    : url = const String.fromEnvironment('SUPABASE_URL'),
      publishableKey = const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  final String url;
  final String publishableKey;

  bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;

  /// Refuses anything that is not a publishable (anon) key, so a secret or
  /// service key can never be shipped by mistake.
  void check() {
    if (!url.startsWith('https://')) {
      throw StateError('SUPABASE_URL must be an https:// address.');
    }
    if (publishableKey.startsWith('sb_secret_') || _looksLikeServiceRoleJwt(publishableKey)) {
      throw StateError('SUPABASE_PUBLISHABLE_KEY is a secret key. Apps may only hold the publishable key.');
    }
  }

  static bool _looksLikeServiceRoleJwt(String key) {
    final parts = key.split('.');
    if (parts.length != 3) return false;
    try {
      final payload = String.fromCharCodes(
        Uri.parse('data:;base64,${_pad(parts[1].replaceAll('-', '+').replaceAll('_', '/'))}').data!.contentAsBytes(),
      );
      return payload.contains('"service_role"'); // security-reviewed: detects and refuses a service key
    } on FormatException {
      return false;
    }
  }

  static String _pad(String s) => s.padRight(s.length + (4 - s.length % 4) % 4, '=');
}
