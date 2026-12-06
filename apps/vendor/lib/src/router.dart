import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'auth/sign_in_screens.dart';
import 'data/backend.dart';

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

/// The portal's pages, behind a sign-in guard: signed out goes to sign-in,
/// signed in but not in a vendor team goes to the "not a vendor" page.
/// The guard only decides what to show; RLS is the real gate.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(vendorAccessProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);
  final router = GoRouter(
    initialLocation: Routes.dashboard,
    refreshListenable: refresh,
    redirect: (_, state) => guardRedirect(ref.read(vendorAccessProvider), state.uri),
    routes: [
      GoRoute(path: '/', redirect: (_, _) => Routes.dashboard),
      GoRoute(path: Routes.signIn, builder: (_, _) => const SignInScreen()),
      GoRoute(
        path: Routes.signInCode,
        // Opened without an email (reload, shared link): start again.
        redirect: (_, state) => ref.read(signInEmailProvider).isEmpty ? Routes.signIn : null,
        builder: (_, _) => const SignInCodeScreen(),
      ),
      GoRoute(path: Routes.checking, builder: (_, _) => const CheckingScreen()),
      GoRoute(path: Routes.notVendor, builder: (_, _) => const NotVendorScreen()),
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
  ref.onDispose(router.dispose);
  return router;
});

const _signInPages = {Routes.signIn, Routes.signInCode};
const _gatePages = {Routes.checking, Routes.notVendor, ..._signInPages};

/// Pages anyone can open: the install help (M1).
const _openPages = {Routes.install};

/// Where [access] lets someone asking for [uri] go; null to stay.
String? guardRedirect(VendorAccess access, Uri uri) {
  final path = uri.path;
  if (_openPages.contains(path)) return null;
  final from =
      _safeFrom(uri.queryParameters['from']) ?? (_gatePages.contains(path) || path == '/' ? null : uri.toString());
  String withFrom(String to) =>
      (from == null || from == Routes.dashboard) ? to : Uri(path: to, queryParameters: {'from': from}).toString();

  switch (access) {
    case VendorAccess.signedOut:
      return _signInPages.contains(path) ? null : withFrom(Routes.signIn);
    case VendorAccess.checking:
      return path == Routes.checking ? null : withFrom(Routes.checking);
    case VendorAccess.notVendor:
      return path == Routes.notVendor ? null : Routes.notVendor;
    case VendorAccess.vendor:
      return _gatePages.contains(path) ? (from ?? Routes.dashboard) : null;
  }
}

/// Only a path inside the portal ("/pools/12"), never another site.
String? _safeFrom(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//') || from.contains('\\')) return null;
  final path = Uri.tryParse(from)?.path;
  if (path == null || _gatePages.contains(path)) return null;
  return from;
}
