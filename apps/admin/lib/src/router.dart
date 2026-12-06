import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/disputes/dispute_screen.dart';
import 'features/inspections/inspection_screen.dart';
import 'features/queue/queue_screen.dart';
import 'features/resources/resources_screen.dart';
import 'features/rules/rules_screen.dart';
import 'features/vendors/vendors_screen.dart';
import 'features/vetting/vetting_screen.dart';
import 'routes.dart';
import 'shell/admin_shell.dart';

/// Every admin page sits inside the same side navigation. Signing in and
/// the staff check come with the Supabase wiring; the router guard will be
/// UX only, because row level security is the real gate.
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: Routes.queue,
    routes: [
      ShellRoute(
        builder: (context, state, child) => AdminShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: Routes.queue,
            pageBuilder: (_, _) => const NoTransitionPage(child: QueueScreen()),
          ),
          GoRoute(
            path: Routes.vetting,
            pageBuilder: (_, _) => const NoTransitionPage(child: VettingScreen()),
          ),
          GoRoute(
            path: Routes.inspections,
            pageBuilder: (_, _) => const NoTransitionPage(child: InspectionScreen()),
          ),
          GoRoute(
            path: Routes.disputes,
            pageBuilder: (_, _) => const NoTransitionPage(child: DisputeScreen()),
          ),
          GoRoute(
            path: Routes.vendors,
            pageBuilder: (_, _) => const NoTransitionPage(child: VendorsScreen()),
          ),
          GoRoute(
            path: Routes.resources,
            pageBuilder: (_, _) => const NoTransitionPage(child: ResourcesScreen()),
          ),
          GoRoute(
            path: Routes.rules,
            pageBuilder: (_, _) => const NoTransitionPage(child: RulesScreen()),
          ),
        ],
      ),
    ],
  );
});
