import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

/// Whether this build may start. With a Supabase publishable key it always
/// may. Without one it would run on sample data, signed in as a sample
/// vendor: debug and profile builds (and tests) may, a release build only
/// when built with `--dart-define=ALLOW_SAMPLE_DATA=true`. Same rule as the
/// member app: a release build never pretends.
bool appMayStart({required bool release, required bool hasKey, required bool allowSample}) =>
    hasKey || !release || allowSample;

/// Whether the Stripe key in this build may be used. No key is fine (the
/// bank step then refuses on its own). Anything that is not a publishable
/// `pk_` key, above all a secret `sk_` or restricted `rk_` key, stops the
/// portal at start-up, so the first smoke test catches it.
bool stripeKeyAcceptable(String key) => key.isEmpty || key.startsWith('pk_');

/// `--dart-define=ALLOW_SAMPLE_DATA=true` lets a release build run on sample
/// data (demos only, never production).
const allowSampleData = bool.fromEnvironment('ALLOW_SAMPLE_DATA');

/// The plain sentence shown when [appMayStart] says no.
const notSetUpMessage = "This build isn't set up. Poolr needs to set its server address before it can run.";

/// Shown instead of the portal when [appMayStart] says no. Off-canvas: no
/// board shows this state.
class NotSetUpApp extends StatelessWidget {
  const NotSetUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Poolr for vendors',
      debugShowCheckedModeBanner: false,
      theme: PoolrTheme.light(),
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
      supportedLocales: const [Locale('en', 'GB')],
      locale: const Locale('en', 'GB'),
      home: const NotSetUpScreen(),
    );
  }
}

class NotSetUpScreen extends StatelessWidget {
  const NotSetUpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(notSetUpMessage, textAlign: TextAlign.center, style: PoolrType.bodyMd),
        ),
      ),
    );
  }
}
