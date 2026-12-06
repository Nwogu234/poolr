import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'supabase_api.dart';
import 'supabase_auth.dart';

/// Starts Supabase once, at app start, and returns the two objects the app
/// hands to its repositories.
///
/// [authStorage]: where the session is kept. Leave null on the web (the
/// SDK's default browser storage, short-lived tokens, no "remember me");
/// the member app passes secure storage on mobile.
Future<({SupabasePoolrApi api, SupabaseAuthRepository auth})> initPoolrSupabase(
  PoolrSupabaseConfig config, {
  LocalStorage? authStorage,
}) async {
  config.check();
  final sb = await Supabase.initialize(
    url: config.url,
    publishableKey: config.publishableKey,
    authOptions: FlutterAuthClientOptions(localStorage: authStorage),
  );
  return (api: SupabasePoolrApi(sb.client), auth: SupabaseAuthRepository(sb.client.auth));
}
