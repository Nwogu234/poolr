import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_member/src/features/onboarding/onboarding_controller.dart';
import 'package:poolr_member/src/providers.dart';

import 'helpers.dart';

void main() {
  testWidgets('signed-out people land on Welcome', (tester) async {
    await pumpMemberApp(tester);
    expect(find.text('Join or start a pool for free'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('Welcome has three slides: Next, swipe and Skip all move on', (tester) async {
    await pumpMemberApp(tester);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('When 3 businesses join, it starts'), findsOneWidget);
    expect(find.text('3 joined. It starts!'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('More businesses, lower price for all'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    expect(find.text('Skip'), findsNothing);

    await tester.drag(find.byType(PageView), const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
  });

  testWidgets('I already have an account works from the first slide', (tester) async {
    await pumpMemberApp(tester);
    await tester.tap(find.text('I already have an account'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('sign up end to end: email, code, business, interests, choices, done, home', (tester) async {
    final app = await pumpMemberApp(tester);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'sam@example.com');
    await tester.tap(find.text('Email me a code'));
    await tester.pumpAndSettle();
    expect(find.text('Check your email'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '482913');
    await tester.pumpAndSettle();
    expect(find.text('Tell us your business'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Harlow');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Harlow Physio Ltd'));
    await tester.enterText(find.byType(TextField).at(1), 'Sam Harlow');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('What does your business pay for?'), findsOneWidget);

    await tester.tap(find.text('Payroll'));
    await tester.tap(find.text('Accounting'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(app.account.interests, {'c_payroll', 'c_accounting'});

    expect(find.text('Two quick choices'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text("You're in, Sam"), findsOneWidget);
    expect(find.text('Payflow'), findsOneWidget);
    expect(find.text('Ledgerly'), findsOneWidget);

    await tester.tap(find.text('Go to Poolr Deals'));
    await tester.pumpAndSettle();
    expect(find.text('Pools filling now'), findsOneWidget);
    expect(find.text('Harlow Physio Ltd'), findsOneWidget);
  });

  testWidgets('sample build: any company name works and the code screen says no email is sent', (tester) async {
    await pumpMemberApp(tester, overrides: [sampleBuildProvider.overrideWithValue(true)]);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'me@example.com');
    await tester.tap(find.text('Email me a code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sample app: no email is sent'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    expect(find.text('Tell us your business'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Kettle and Co');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kettle and Co Ltd'));
    await tester.enterText(find.byType(TextField).at(1), 'Sam');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('What does your business pay for?'), findsOneWidget);
  });

  testWidgets('a normal build shows no sample hint on the code screen', (tester) async {
    final app = await pumpMemberApp(tester);
    app.container.read(onboardingProvider.notifier)
      ..start(EntryPath.signUp)
      ..setEmail('sam@example.com');
    await app.go('/signup/code');
    expect(find.textContaining('Sample app'), findsNothing);
  });

  testWidgets('a wrong code says so and stays on the code screen', (tester) async {
    final app = await pumpMemberApp(tester);
    app.container.read(onboardingProvider.notifier)
      ..start(EntryPath.signUp)
      ..setEmail('sam@example.com');
    await app.go('/signup/code');
    await tester.enterText(find.byType(TextField), '000000');
    await tester.pumpAndSettle();
    expect(find.text("That code didn't work. Check it, or send a new one."), findsOneWidget);
    expect(find.text('Check your email'), findsOneWidget);
  });

  testWidgets('business step needs a company from the register', (tester) async {
    await pumpMemberApp(tester, location: '/signup/business');
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Pick your company from the list'), findsOneWidget);
  });

  testWidgets('email must look like an email', (tester) async {
    await pumpMemberApp(tester, location: '/signup');
    await tester.enterText(find.byType(TextField), 'not-an-email');
    await tester.tap(find.text('Email me a code'));
    await tester.pump();
    expect(find.text('Enter your work email'), findsOneWidget);
  });
}
