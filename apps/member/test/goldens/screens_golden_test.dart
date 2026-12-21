import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/onboarding/onboarding_controller.dart';

import '../helpers.dart';

/// One golden per board, filled with the board's sample data, so review
/// can compare the build with the design side by side.
void main() {
  testWidgets('O1 welcome', (tester) async {
    await pumpMemberApp(tester);
    await expectScreen(tester, 'o1_welcome');
  });

  testWidgets('O1 welcome, slide 2', (tester) async {
    await pumpMemberApp(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'o1_welcome_2');
  });

  testWidgets('O1 welcome, slide 3', (tester) async {
    await pumpMemberApp(tester);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'o1_welcome_3');
  });

  testWidgets('O2 create account', (tester) async {
    await pumpMemberApp(tester, location: '/signup');
    await tester.enterText(find.byType(TextField), 'sam@example.com');
    await tester.pump();
    await expectScreen(tester, 'o2_create_account');
  });

  testWidgets('O3 email code', (tester) async {
    final app = await pumpMemberApp(tester);
    app.container.read(onboardingProvider.notifier)
      ..start(EntryPath.signUp)
      ..setEmail('sam@example.com');
    await app.go('/signup/code');
    await tester.enterText(find.byType(TextField), '4829');
    await tester.pump(const Duration(seconds: 18));
    await expectScreen(tester, 'o3_email_code');
  });

  testWidgets('O4 business', (tester) async {
    final app = await pumpMemberApp(tester);
    app.container.read(onboardingProvider.notifier)
      ..setCompany(SampleData.harlowPhysio)
      ..setName('Sam Harlow');
    await app.go('/signup/business');
    await expectScreen(tester, 'o4_business');
  });

  testWidgets('O5 interests', (tester) async {
    final app = await pumpMemberApp(tester);
    final c = app.container.read(onboardingProvider.notifier);
    for (final id in ['c_payroll', 'c_accounting', 'c_booking']) {
      c.toggleInterest(id);
    }
    await app.go('/signup/interests');
    await expectScreen(tester, 'o5_interests');
  });

  testWidgets('O6 choices', (tester) async {
    await pumpMemberApp(tester, location: '/signup/choices');
    await expectScreen(tester, 'o6_choices');
  });

  testWidgets('O7 done', (tester) async {
    final app = await pumpMemberApp(
      tester,
      user: const AppUser(
        id: 'u_sam',
        email: 'sam@example.com',
        fullName: 'Sam Harlow',
        businessId: 'b_harlow',
        businessName: 'Harlow Physio Ltd',
      ),
    );
    final c = app.container.read(onboardingProvider.notifier);
    for (final id in ['c_payroll', 'c_accounting', 'c_booking']) {
      c.toggleInterest(id);
    }
    await app.go('/signup/done');
    await expectScreen(tester, 'o7_done');
  });

  testWidgets('O8 sign in', (tester) async {
    await pumpMemberApp(tester, location: '/signin');
    await tester.enterText(find.byType(TextField), 'sam@example.com');
    await tester.pump();
    await expectScreen(tester, 'o8_sign_in');
  });

  testWidgets('1 invite link', (tester) async {
    await pumpMemberApp(tester, location: '/p/payflow-bright-dental');
    await expectScreen(tester, '01_invite');
  });

  testWidgets('1b web sign-up', (tester) async {
    final app = await pumpMemberApp(tester);
    app.container.read(onboardingProvider.notifier)
      ..start(EntryPath.webInvite, inviteSlug: 'payflow-bright-dental')
      ..setCompany(SampleData.harlowPhysio)
      ..setName('Sam Harlow')
      ..setEmail('sam@example.com');
    await app.go('/p/payflow-bright-dental/join');
    await expectScreen(tester, '01b_web_signup');
  });

  testWidgets('2 Poolr Deals', (tester) async {
    await pumpMemberApp(tester, user: aisha);
    await expectScreen(tester, '02_deals');
  });
}
