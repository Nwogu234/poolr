import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart' show PoolrColors;

import 'src/app.dart';
import 'src/data/account/supabase_account_repository.dart';
import 'src/providers.dart';
import 'src/startup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Web: real paths (https://poolr.co.uk/p/<slug>), not #/p/<slug>, so
  // invite links and App Links / Universal Links share one address.
  usePathUrlStrategy();
  final hasKey = supabaseConfig.publishableKey.isNotEmpty;
  if (!appMayStart(release: kReleaseMode, hasKey: hasKey, allowSample: allowSampleData)) {
    // A release build without a backend would sign anyone in on sample data.
    runApp(const NotSetUpApp());
    return;
  }
  final overrides = <Override>[];
  if (hasKey) {
    // Session storage: keychain / keystore on iOS and Android (the package's
    // SecureSessionStorage), the SDK's default on the web.
    final backend = await initPoolrSupabase(supabaseConfig);
    overrides.addAll([
      poolrApiProvider.overrideWithValue(backend.api),
      poolrAuthProvider.overrideWithValue(backend.auth),
    ]);
  }
  final container = ProviderContainer(overrides: overrides);
  final account = container.read(accountRepositoryProvider);
  if (account is SupabaseAccountRepository) {
    // Turn a saved session into a user before the first route is chosen.
    await account.ready.timeout(const Duration(seconds: 5), onTimeout: () {});
  }
  Widget app = UncontrolledProviderScope(container: container, child: const PoolrMemberApp());
  if (!hasKey && allowSampleData) {
    // A sample-data test build (never a store build): say so on every screen.
    app = Directionality(
      textDirection: TextDirection.ltr,
      child: Banner(message: 'SAMPLE', location: BannerLocation.topEnd, color: PoolrColors.blue, child: app),
    );
  }
  runApp(app);
}
