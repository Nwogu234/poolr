import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'router.dart';

/// The admin portal: Flutter Web, staff only. English only, so strings live
/// in the screens rather than in an ARB file.
class PoolrAdminApp extends ConsumerWidget {
  const PoolrAdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Poolr admin',
      debugShowCheckedModeBanner: false,
      theme: PoolrTheme.light(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
