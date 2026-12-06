import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'router.dart';

class PoolrVendorApp extends ConsumerWidget {
  const PoolrVendorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Poolr for vendors',
      debugShowCheckedModeBanner: false,
      theme: PoolrTheme.light(),
      routerConfig: ref.watch(routerProvider),
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
      supportedLocales: const [Locale('en', 'GB')],
      locale: const Locale('en', 'GB'),
    );
  }
}
