import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'secure_storage.dart';
import 'supabase_api.dart';
import 'supabase_auth.dart';

/// Starts Supabase once, at app start, and returns the two objects the app
/// hands to its repositories.
///
/// [authStorage]: where the session is kept. Left null, iOS and Android use
/// the keychain / keystore ([SecureSessionStorage]) and the web keeps the
/// SDK's default browser storage (short-lived tokens, no "remember me").
Future<({SupabasePoolrApi api, SupabaseAuthRepository auth})> initPoolrSupabase(
  PoolrSupabaseConfig config, {
  LocalStorage? authStorage,
}) async {
  config.check();
  final sb = await Supabase.initialize(
    url: config.url,
    publishableKey: config.publishableKey,
    authOptions: FlutterAuthClientOptions(localStorage: authStorage ?? defaultSessionStorage()),
  );
  return (api: SupabasePoolrApi(sb.client), auth: SupabaseAuthRepository(sb.client.auth));
}

/// Secure storage on iOS and Android; null (the SDK default) elsewhere.
@visibleForTesting
LocalStorage? defaultSessionStorage({TargetPlatform? platform, bool isWeb = kIsWeb}) {
  if (isWeb) return null;
  return switch (platform ?? defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.android => SecureSessionStorage(),
    _ => null,
  };
}
