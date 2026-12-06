import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_member/src/app.dart';
import 'package:poolr_member/src/common/load_failed_screen.dart';
import 'package:poolr_member/src/data/account/install_id.dart';
import 'package:poolr_member/src/data/account/supabase_account_repository.dart';
import 'package:poolr_member/src/features/onboarding/business_screen.dart';
import 'package:poolr_member/src/providers.dart';
import 'package:poolr_member/src/router.dart';
import 'package:poolr_member/src/routes.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../helpers.dart';
import 'flaky_api.dart';

const _email = 'aisha@example.com';
const _uid = 'u_$_email';

void main() {
  final now = DateTime.utc(2026, 12, 6, 19);
  late FlakyApi api;

  void withBusiness() => api
    ..table('profiles', [
      {'id': _uid, 'full_name': 'Aisha Okafor'},
    ])
    ..table('business_members', [
      {'business_id': 'b_bright', 'user_id': _uid, 'role': 'owner'},
    ])
    ..table('businesses', [
      {'id': 'b_bright', 'name': 'Bright Dental Ltd', 'company_number': '09876543'},
    ]);

  void withoutBusiness() => api
    ..table('profiles', [])
    ..table('business_members', []);

  SupabaseAccountRepository repo({bool signedIn = true}) => SupabaseAccountRepository(
    api: api,
    auth: FakeAuthRepository(
      signedIn: signedIn ? PoolrSession(userId: _uid, email: _email, signedInAt: now) : null,
      clock: () => now,
    ),
    installIds: MemoryInstallIdStore(),
    clock: () => now,
  );

  int selectsOf(String table) => api.calls.where((c) => c.$1 == 'select' && c.$2 == table).length;

  setUp(() {
    api = FlakyApi()..onRpc('register_device', (_) => {'new_device': false});
  });

  group('start-up read of the account', () {
    for (final table in ['profiles', 'business_members']) {
      test('a failing read of $table is loadFailed, not "no business yet"', () async {
        withBusiness();
        api.failing.add(table);
        final r = repo();
        await r.ready;
        expect(r.loadFailed, isTrue);
        expect(r.currentUser?.id, _uid);
      });
    }

    test('a successful read with no business is not loadFailed', () async {
      withoutBusiness();
      final r = repo();
      await r.ready;
      expect(r.loadFailed, isFalse);
      expect(r.currentUser?.isOnboarded, isFalse);
    });

    test('retryLoad reads again and clears loadFailed once it works', () async {
      withBusiness();
      api.failing.add('profiles');
      final r = repo();
      await r.ready;
      await r.retryLoad();
      expect(r.loadFailed, isTrue);
      api.failing.clear();
      await r.retryLoad();
      expect(r.loadFailed, isFalse);
      expect(r.currentUser?.businessId, 'b_bright');
      expect(selectsOf('profiles'), 3);
    });

    test('a code sign-in whose account read fails is loadFailed', () async {
      withBusiness();
      api.failing.add('business_members');
      final r = repo(signedIn: false);
      await r.ready;
      final u = await r.verifyEmailCode(_email, '123456');
      expect(u.id, _uid);
      expect(r.loadFailed, isTrue);
    });

    test('signing out clears loadFailed', () async {
      withBusiness();
      api.failing.add('profiles');
      final r = repo();
      await r.ready;
      await r.signOut();
      expect(r.loadFailed, isFalse);
      expect(r.currentUser, isNull);
    });
  });

  group('router', () {
    Future<SupabaseAccountRepository> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final r = repo();
      await tester.runAsync(() => r.ready);
      final container = ProviderContainer(
        overrides: [accountRepositoryProvider.overrideWithValue(r), clockProvider.overrideWithValue(() => boardTime)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PoolrMemberApp()));
      await tester.pumpAndSettle();
      return r;
    }

    String location(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(Navigator).first)).read(routerProvider).state.uri.path;

    testWidgets('a failed read shows "Try again", not the business step (O4)', (tester) async {
      withBusiness();
      api.failing.add('profiles');
      await pump(tester);
      expect(find.byType(LoadFailedScreen), findsOneWidget);
      expect(find.byType(BusinessScreen), findsNothing);
      expect(find.text("We couldn't load your account. Check your connection."), findsOneWidget);
      expect(location(tester), Routes.loadFailed);
    });

    testWidgets('a failed read of business_members also shows "Try again"', (tester) async {
      withBusiness();
      api.failing.add('business_members');
      await pump(tester);
      expect(find.byType(LoadFailedScreen), findsOneWidget);
      expect(find.byType(BusinessScreen), findsNothing);
    });

    testWidgets('"Try again" reads again and goes on to the deals', (tester) async {
      withBusiness();
      api.failing.add('profiles');
      await pump(tester);
      final before = selectsOf('profiles');

      // Still offline: stays on the retry page.
      await tester.tap(find.text('Try again'));
      await tester.runAsync(pumpEventQueue);
      await tester.pumpAndSettle();
      expect(selectsOf('profiles'), before + 1);
      expect(find.byType(LoadFailedScreen), findsOneWidget);

      api.failing.clear();
      await tester.tap(find.text('Try again'));
      await tester.runAsync(pumpEventQueue);
      await tester.pumpAndSettle();
      expect(selectsOf('profiles'), before + 2);
      expect(find.byType(LoadFailedScreen), findsNothing);
      expect(find.byType(BusinessScreen), findsNothing);
      expect(location(tester), Routes.deals);
    });

    testWidgets('"Try again" that finds no business goes to the business step', (tester) async {
      withoutBusiness();
      api.failing.add('profiles');
      await pump(tester);
      api.failing.clear();
      await tester.tap(find.text('Try again'));
      await tester.runAsync(pumpEventQueue);
      await tester.pumpAndSettle();
      expect(find.byType(BusinessScreen), findsOneWidget);
    });

    testWidgets('only a successful read with no business routes to O4', (tester) async {
      withoutBusiness();
      await pump(tester);
      expect(find.byType(BusinessScreen), findsOneWidget);
      expect(find.byType(LoadFailedScreen), findsNothing);
    });
  });
}
