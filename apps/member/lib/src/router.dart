import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'features/deals/deal_screen.dart';
import 'features/deals/report_screen.dart';
import 'features/deals/vendor_screen.dart';
import 'features/home/deals_screen.dart';
import 'features/home/home_shell.dart';
import 'features/inbox/inbox_screen.dart';
import 'features/invite/invite_screen.dart';
import 'features/invite/web_signup_screen.dart';
import 'features/onboarding/business_screen.dart';
import 'features/onboarding/choices_screen.dart';
import 'features/onboarding/done_screen.dart';
import 'features/onboarding/email_code_screen.dart';
import 'features/onboarding/email_entry_screen.dart';
import 'features/onboarding/interests_screen.dart';
import 'features/onboarding/welcome_screen.dart';
import 'features/pools/comments_screen.dart';
import 'features/pools/connect_pool_screen.dart';
import 'features/pools/joined_screen.dart';
import 'features/pools/leave_pool_screen.dart';
import 'features/pools/my_pools_screen.dart';
import 'features/pools/pool_screen.dart';
import 'features/pools/pro_screen.dart';
import 'features/pools/start_pool_screen.dart';
import 'l10n.dart';
import 'providers.dart';
import 'routes.dart';

/// Routes anyone can open without being signed in.
bool _isPublic(String path) =>
    path == Routes.welcome || path == Routes.signIn || path.startsWith('/signup') || path.startsWith('/p/');

final routerProvider = Provider<GoRouter>((ref) {
  final repo = ref.watch(accountRepositoryProvider);
  final refresh = ValueNotifier<int>(0);
  final sub = repo.watchUser().listen((_) => refresh.value++);
  ref.onDispose(() {
    sub.cancel();
    refresh.dispose();
  });

  return GoRouter(
    initialLocation: Routes.deals,
    refreshListenable: refresh,
    redirect: (context, state) {
      final user = repo.currentUser;
      final path = state.uri.path;
      if (user == null) return _isPublic(path) ? null : Routes.welcome;
      // Signed in but onboarding unfinished: finish the business step first.
      if (!user.isOnboarded && !_isPublic(path)) return Routes.business;
      return null;
    },
    routes: [
      GoRoute(path: Routes.welcome, builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: Routes.createAccount, builder: (_, _) => const EmailEntryScreen(signIn: false)),
      GoRoute(path: Routes.emailCode, builder: (_, _) => const EmailCodeScreen()),
      GoRoute(path: Routes.business, builder: (_, _) => const BusinessScreen()),
      GoRoute(path: Routes.interests, builder: (_, _) => const InterestsScreen()),
      GoRoute(path: Routes.choices, builder: (_, _) => const ChoicesScreen()),
      GoRoute(path: Routes.done, builder: (_, _) => const DoneScreen()),
      GoRoute(path: Routes.signIn, builder: (_, _) => const EmailEntryScreen(signIn: true)),
      GoRoute(
        path: '/p/:slug',
        builder: (_, s) => InviteScreen(slug: s.pathParameters['slug']!),
        routes: [
          GoRoute(
            path: 'join',
            builder: (_, s) => WebSignUpScreen(slug: s.pathParameters['slug']!),
          ),
          GoRoute(path: 'code', builder: (_, _) => const EmailCodeScreen()),
        ],
      ),
      GoRoute(
        path: '/deal/:id',
        builder: (_, s) => DealScreen(dealId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/vendor/:id',
        builder: (_, s) => VendorScreen(vendorId: s.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'report',
            builder: (_, s) => ReportScreen(vendorId: s.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(path: Routes.inbox, builder: (_, _) => const InboxScreen()),
      GoRoute(
        path: '/pools/:id',
        builder: (_, s) => PoolScreen(poolId: s.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'joined',
            builder: (_, s) => JoinedScreen(poolId: s.pathParameters['id']!),
          ),
          GoRoute(
            path: 'comments',
            builder: (_, s) => CommentsScreen(poolId: s.pathParameters['id']!),
          ),
          GoRoute(
            path: 'leave',
            builder: (_, s) => LeavePoolScreen(poolId: s.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(path: Routes.start, builder: (_, _) => const StartPoolScreen()),
      GoRoute(
        path: '/connect/:id',
        builder: (_, s) => ConnectPoolScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(path: Routes.pro, builder: (_, _) => const ProScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.deals, builder: (_, _) => const DealsScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.resources,
                builder: (context, _) => UpcomingTab(title: context.l10n.tabResources),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.pools, builder: (_, _) => const MyPoolsScreen())],
          ),
        ],
      ),
    ],
  );
});
