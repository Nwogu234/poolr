import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_vendor/src/features/payouts/payouts_data.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('board: tiles, schedule and cards for Payflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.payouts);

    expect(find.text('When you get paid'), findsOneWidget);
    expect(find.text('Next payout · Tue 9 December'), findsOneWidget);
    expect(find.text('£1,026.00'), findsWidgets);
    expect(find.text('On its way to Barclays ••4471'), findsOneWidget);
    expect(find.text('After that · Tue 16 December'), findsOneWidget);
    expect(find.text('£122.40'), findsWidgets);
    expect(find.text('Leeds Salons pool · see below'), findsOneWidget);
    expect(find.text('You have no strikes, so nothing is held back'), findsOneWidget);

    expect(find.text('Poolr fee (10%)'), findsOneWidget);
    expect(find.text('−£182.40'), findsOneWidget);
    expect(find.text('£1,641.60'), findsOneWidget);
    expect(find.text('Held until delivery'), findsWidgets);
    expect(find.text('Why £122.40 is held'), findsOneWidget);

    // Only the bank name and last 4 digits, never a full number.
    expect(find.text('Barclays ••4471 · Payflow Ltd'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d{5,}')), findsNothing);

    await expectScreen(tester, 'payouts');
  });

  testWidgets('Mark setup done releases the held £122.40', (tester) async {
    await pumpVendorApp(tester, location: Routes.payouts);
    await tester.ensureVisible(find.text('Mark setup done'));
    await tester.tap(find.text('Mark setup done'));
    await tester.pumpAndSettle();

    expect(find.text('Leeds Salons pool · see below'), findsNothing);
    expect(find.text('Nothing held right now'), findsOneWidget);
    expect(find.text('£0.00'), findsNWidgets(2));
    // The row now shows Scheduled twice (16 Dec and 23 Dec).
    expect(find.text('Scheduled'), findsNWidgets(3));
    final button = tester.widget<InkWell>(
      find.ancestor(of: find.text('Mark setup done'), matching: find.byType(InkWell)),
    );
    expect(button.onTap, isNull);
  });

  testWidgets('links: message Glow Studio and see your inspection', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.payouts);
    await tester.ensureVisible(find.text('Message Glow Studio'));
    await tester.tap(find.text('Message Glow Studio'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.pool('pool-7'));

    await app.go(Routes.payouts);
    await tester.ensureVisible(find.text('See your inspection'));
    await tester.tap(find.text('See your inspection'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.inspections);

    await app.go(Routes.payouts);
    await tester.tap(find.text('Download statement (CSV)'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.payouts);
  });

  testWidgets('new vendor: 10% reserve tile and reserve column', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.payouts,
      overrides: [payoutsProvider.overrideWithValue(newVendorPayouts)],
    );
    expect(find.text('New vendor reserve'), findsOneWidget);
    expect(find.text('£266.76'), findsOneWidget);
    expect(find.text('10% held for your first 90 days · released 29 December'), findsOneWidget);
    expect(find.text('£102.60 reserve'), findsOneWidget);
    expect(find.text('£923.40'), findsWidgets);
    expect(find.text('Poolr Protection Reserve'), findsNothing);
    await expectScreen(tester, 'payouts_new_vendor');
  });

  testWidgets('bank change: payouts paused for 3 days', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.payouts,
      overrides: [payoutsProvider.overrideWithValue(bankPausedPayouts)],
    );
    expect(find.text('Payouts paused until Tue 8 December while we check your new bank account.'), findsOneWidget);
    expect(find.text('Paused until Tue 8 December'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('Lloyds ••2093 · Payflow Ltd'), findsOneWidget);
    expect(find.textContaining('Barclays'), findsNothing);
    await expectScreen(tester, 'payouts_bank_paused');
  });

  testWidgets('phone: no overflow in any state', (tester) async {
    for (final data in [payflowPayouts, newVendorPayouts, bankPausedPayouts]) {
      await pumpVendorApp(
        tester,
        location: Routes.payouts,
        size: phone,
        overrides: [payoutsProvider.overrideWithValue(data)],
      );
      expect(find.text('When you get paid'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
