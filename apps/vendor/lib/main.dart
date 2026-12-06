import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'src/app.dart';
import 'src/data/backend.dart';
import 'src/data/sample_backend.dart';
import 'src/startup.dart';

/// Runs on Supabase when built with
/// `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`
/// (the publishable key only, never a secret key). Without them it runs on
/// sample data, signed in as Payflow Ltd, except in a release build, which
/// refuses to start unless built with `--dart-define=ALLOW_SAMPLE_DATA=true`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const config = PoolrSupabaseConfig.fromEnvironment();
  const stripeKey = String.fromEnvironment('STRIPE_PUBLISHABLE_KEY');
  if (!appMayStart(release: kReleaseMode, hasKey: config.isConfigured, allowSample: allowSampleData) ||
      !stripeKeyAcceptable(stripeKey)) {
    // A release build without a backend would sign anyone in on sample data,
    // and a Stripe key that is not pk_ must never be used.
    runApp(const NotSetUpApp());
    return;
  }
  final PoolrApi api;
  final AuthRepository auth;
  if (config.isConfigured) {
    (:api, :auth) = await initPoolrSupabase(config);
  } else {
    (:api, :auth) = sampleBackend();
  }
  runApp(
    ProviderScope(
      overrides: [poolrApiProvider.overrideWithValue(api), authRepositoryProvider.overrideWithValue(auth)],
      child: const PoolrVendorApp(),
    ),
  );
}
