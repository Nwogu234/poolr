import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show EmptyLocalStorage;

import 'src/app.dart';
import 'src/auth/admin_auth_repository.dart';
import 'src/auth/supabase_admin_auth.dart';
import 'src/backend_mode.dart';
import 'src/data/admin_api.dart';
import 'src/data/supabase_admin_api.dart';

/// Runs on Supabase when built with
/// `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`
/// (the publishable key only, never a secret key). Without them it runs on
/// sample data, but a release build only does that with
/// `--dart-define=POOLR_SAMPLE_DATA=true`; otherwise it refuses to start.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const config = PoolrSupabaseConfig.fromEnvironment();
  final List<Override> overrides;
  if (config.isConfigured) {
    // Session in memory only: a reload signs staff out anyway (the staff
    // token is memory-only), so the browser keeps no session or refresh token.
    final (:api, :auth) = await initPoolrSupabase(config, authStorage: const EmptyLocalStorage());
    overrides = [
      backendModeProvider.overrideWithValue(BackendMode.supabase),
      adminApiProvider.overrideWithValue(SupabaseAdminApi(api)),
      adminAuthRepositoryProvider.overrideWithValue(SupabaseAdminAuthRepository(auth, api)),
    ];
  } else if (sampleDataAllowed()) {
    overrides = [backendModeProvider.overrideWithValue(BackendMode.sample)];
  } else {
    runApp(const _NotConfigured());
    return;
  }
  runApp(ProviderScope(overrides: overrides, child: const PoolrAdminApp()));
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();

  @override
  Widget build(BuildContext context) => const MaterialApp(
    home: Scaffold(body: Center(child: Text('This build of Poolr admin has no server set up.'))),
  );
}
