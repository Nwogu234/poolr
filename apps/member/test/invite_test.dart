import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('invite link opens signed out and shows the pool', (tester) async {
    await pumpMemberApp(tester, location: '/p/payflow-bright-dental');
    // Signed out: first name and business only, never the full name (CLEMENCE, 6 Dec).
    expect(find.text('Aisha from Bright Dental Ltd has invited you to pool on Payflow'), findsOneWidget);
    expect(find.textContaining('Okafor'), findsNothing);
    expect(find.text('Join this pool for free'), findsOneWidget);
    expect(find.text('No charge until 3 businesses join. No app needed.'), findsOneWidget);
    expect(find.text('£38'), findsOneWidget);
  });

  testWidgets('an unknown link explains itself', (tester) async {
    await pumpMemberApp(tester, location: '/p/nope');
    expect(find.textContaining("doesn't work any more"), findsOneWidget);
  });

  testWidgets('join from the invite goes to web sign-up then the email code', (tester) async {
    await pumpMemberApp(tester, location: '/p/payflow-bright-dental');
    await tester.tap(find.text('Join this pool for free'));
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 2 · then your card'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '10293847');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Harlow Physio Ltd'));
    await tester.enterText(find.byType(TextField).at(1), 'Sam Harlow');
    await tester.enterText(find.byType(TextField).at(2), 'sam@harlowphysio.co.uk');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Check your email'), findsOneWidget);
  });
}
