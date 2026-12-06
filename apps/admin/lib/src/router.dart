import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'auth/admin_auth_repository.dart';
import 'auth/no_access_screen.dart';
import 'auth/sign_in_screen.dart';
import 'auth/staff_session.dart';
import 'features/disputes/dispute_screen.dart';
import 'features/inspections/inspection_screen.dart';
import 'features/queue/queue_screen.dart';
import 'features/resources/resources_screen.dart';
import 'features/rules/rules_screen.dart';
import 'features/vendors/vendors_screen.dart';
import 'features/vetting/vetting_screen.dart';
import 'providers.dart';
import 'routes.dart';
import 'shell/admin_shell.dart';

/// Pages only some roles may open. The server checks every call again: this
/// guard is UX only, row level security and the RPCs' role checks are the
/// real gate.
bool roleMayOpen(StaffRole role, String path) => switch (path) {
  Routes.rules => role == StaffRole.admin,
  _ => true,
};

/// Every admin page sits inside the same side navigation, behind sign-in.
final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(adminAuthRepositoryProvider);
  final clock = ref.watch(clockProvider);
  final refresh = ValueNotifier<int>(0);
  final sub = auth.watch().listen((_) => refresh.value++);
  ref.onDispose(() {
    sub.cancel();
    refresh.dispose();
  });

  return GoRouter(
    initialLocation: Routes.queue,
    refreshListenable: refresh,
    redirect: (context, state) {
      final path = state.uri.path;
      final s = auth.current;
      if (s == null || s.expiredAt(clock())) {
        if (s != null) auth.signOut();
        return path == Routes.signIn ? null : Routes.signIn;
      }
      final role = s.role;
      if (role == null) return path == Routes.noAccess ? null : Routes.noAccess;
      if (path == Routes.signIn || path == Routes.noAccess) return Routes.queue;
      if (!roleMayOpen(role, path)) return Routes.queue;
      return null;
    },
    routes: [
      GoRoute(path: Routes.signIn, builder: (_, _) => const SignInScreen()),
      GoRoute(path: Routes.noAccess, builder: (_, _) => const NoAccessScreen()),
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

/// The `?id=` of the page on screen (a dispute, vendor or inspection opened
/// from the risk queue), or null. Only plain ids pass.
final routeIdProvider = Provider<String?>((ref) {
  final router = ref.watch(routerProvider);
  void changed() => ref.invalidateSelf();
  router.routerDelegate.addListener(changed);
  ref.onDispose(() => router.routerDelegate.removeListener(changed));
  final id = router.routerDelegate.currentConfiguration.uri.queryParameters['id'];
  return id != null && RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(id) ? id : null;
});
