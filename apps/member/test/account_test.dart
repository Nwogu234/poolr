import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/account/account_providers.dart';
import 'package:poolr_member/src/features/account/account_screen.dart';
import 'package:poolr_member/src/providers.dart';
import 'package:poolr_member/src/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('shows who you are and the summary under each row', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.account);
    expect(find.byType(AccountScreen), findsOneWidget);
    expect(find.text('Aisha Okafor'), findsOneWidget);
    expect(find.text('Owner · Bright Dental Ltd'), findsOneWidget);
    expect(find.text('Business verified'), findsOneWidget);
    expect(find.text('Trusted'), findsOneWidget);
    expect(find.text('Visa ·· 4242, default'), findsOneWidget);
    expect(find.text('Next: £24 on 12 December'), findsOneWidget);
    expect(find.text('1 open, Poolr is reviewing'), findsOneWidget);
    expect(find.text('3 people · who can join pools'), findsOneWidget);
    expect(find.textContaining('Try Poolr Pro'), findsOneWidget);
  });

  testWidgets('Pro members do not see "Try Poolr Pro"', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.account,
      overrides: [proRepositoryProvider.overrideWithValue(MockProRepository(isPro: true))],
    );
    expect(find.textContaining('Try Poolr Pro'), findsNothing);
  });

  testWidgets('no open disputes: no count or subtitle', (tester) async {
    final quiet = MockAccountSummaryRepository.aishaSummary;
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.account,
      overrides: [
        accountSummaryRepositoryProvider.overrideWithValue(
          MockAccountSummaryRepository(
            value: AccountSummary(
              role: quiet.role,
              businessVerified: quiet.businessVerified,
              standing: quiet.standing,
              paymentsOnTime: quiet.paymentsOnTime,
              paymentsDue: quiet.paymentsDue,
              openDisputes: 0,
              teamSize: 1,
            ),
          ),
        ),
      ],
    );
    expect(find.textContaining('open, Poolr is reviewing'), findsNothing);
    expect(find.text('1 person · who can join pools'), findsOneWidget);
  });

  for (final (label, route) in [
    ('Your standing', Routes.standing),
    ('Payment methods', Routes.paymentMethods),
    ('Payments and VAT invoices', Routes.billing),
    ('Problems and disputes', Routes.disputes),
    ('Business details', Routes.businessTeam),
    ('Team and permissions', Routes.businessTeam),
    ('Notifications', Routes.notificationSettings),
    ('Sign-in and security', Routes.privacy),
    ('Privacy and your data', Routes.privacy),
    ('Help centre', Routes.resources),
  ]) {
    testWidgets('"$label" opens $route', (tester) async {
      final app = await pumpMemberApp(tester, user: aisha, location: Routes.account);
      final target = find.textContaining(label);
      await tester.scrollUntilVisible(target, 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(app.router.state.uri.path, route);
    });
  }

  testWidgets('profile card opens business and team, Pro row opens Pro', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: Routes.account);
    await tester.tap(find.text('Aisha Okafor'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.businessTeam);
    await app.go(Routes.account);
    await tester.tap(find.textContaining('Try Poolr Pro'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.pro);
  });

  testWidgets('sign out signs out and goes to Welcome', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: Routes.account);
    final target = find.text('Sign out');
    await tester.scrollUntilVisible(target, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(app.account.currentUser, isNull);
    expect(app.router.state.uri.path, Routes.welcome);
  });

  testWidgets('the account square on the Deals tab opens Account', (tester) async {
    await pumpMemberApp(tester, user: aisha);
    await tester.tap(find.byTooltip('Account and settings').first);
    await tester.pumpAndSettle();
    expect(find.byType(AccountScreen), findsOneWidget);
  });
}
