import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'l10n.dart';

/// Whether this build may start. With a Supabase publishable key it always
/// may. Without one it would run on the board sample data, where any six
/// digits sign anyone in: debug and profile builds (and tests) may, a
/// release build only when built with `--dart-define=ALLOW_SAMPLE_DATA=true`.
/// Same rule as the Stripe guard: a release build never pretends.
bool appMayStart({required bool release, required bool hasKey, required bool allowSample}) =>
    hasKey || !release || allowSample;

/// `--dart-define=ALLOW_SAMPLE_DATA=true` lets a release build run on sample
/// data (demos, store review builds).
const allowSampleData = bool.fromEnvironment('ALLOW_SAMPLE_DATA');

/// Shown instead of the app when [appMayStart] says no. Off-canvas: no board
/// shows this state.
class NotSetUpApp extends StatelessWidget {
  const NotSetUpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appTitle,
      debugShowCheckedModeBanner: false,
      theme: PoolrTheme.light(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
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
          child: Text(context.l10n.notSetUpMessage, textAlign: TextAlign.center, style: PoolrType.bodyMd),
        ),
      ),
    );
  }
}
