import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/dashboard/dashboard_screen.dart';
import 'features/deal/deal_screen.dart';
import 'features/disputes/disputes_screen.dart';
import 'features/inspections/inspection_screen.dart';
import 'features/install/install_screen.dart';
import 'features/payouts/payouts_screen.dart';
import 'features/pool_phone/pool_reply_screen.dart';
import 'features/pools/pools_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/today/today_screen.dart';
import 'features/verify/sign_up_bank_screen.dart';
import 'features/vetting/vetting_screen.dart';
import 'routes.dart';
import 'shell/portal_shell.dart';

/// Sample-data router. Sign-in and the signed-out guard arrive with the
/// Supabase wiring; RLS stays the real gate either way.
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: Routes.dashboard,
    routes: [
      GoRoute(path: '/', redirect: (_, _) => Routes.dashboard),
      GoRoute(path: Routes.signUpBank, builder: (_, _) => const SignUpBankScreen()),
      GoRoute(path: Routes.install, builder: (_, _) => const InstallScreen()),
      ShellRoute(
        builder: (_, state, child) => PortalShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: Routes.dashboard, builder: (_, _) => const DashboardScreen()),
          GoRoute(path: Routes.today, builder: (_, _) => const TodayScreen()),
          GoRoute(path: Routes.deal, builder: (_, _) => const DealScreen()),
          GoRoute(
            path: Routes.pools,
            builder: (_, _) => const PoolsScreen(),
            routes: [
              GoRoute(
                path: ':id',
                // A phone gets the single-pool page (M3); a computer keeps
                // the list with that pool open beside it (V4).
                builder: (context, s) {
                  final id = s.pathParameters['id']!;
                  return isPhone(context) ? PoolReplyScreen(poolId: id) : PoolsScreen(poolId: id);
                },
              ),
            ],
          ),
          GoRoute(path: Routes.payouts, builder: (_, _) => const PayoutsScreen()),
          GoRoute(path: Routes.inspections, builder: (_, _) => const InspectionScreen()),
          GoRoute(path: Routes.disputes, builder: (_, _) => const DisputesScreen()),
          GoRoute(path: Routes.vetting, builder: (_, _) => const VettingScreen()),
          GoRoute(path: Routes.settings, builder: (_, _) => const SettingsScreen()),
        ],
      ),
    ],
  );
});
