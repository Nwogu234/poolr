import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_vendor/src/providers.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('dashboard: greeting, Stamp of Trust and key figures from the board', (tester) async {
    await pumpVendorApp(tester, location: Routes.dashboard);
    expect(find.text('Saturday 5 December'), findsOneWidget);
    expect(find.text('Good evening, Payflow'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
    expect(find.text('74 / 100'), findsOneWidget);
    expect(find.text('Outstanding at 85'), findsOneWidget);
    expect(find.text('11 points to Outstanding'), findsOneWidget);
    for (final t in ['90%', '22 hrs', '100%', '0', '28 of 31 · above average', 'Clean since March']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('£1,026.00'), findsOneWidget);
    // The board says Tue; 9 and 16 December 2026 are Wednesdays.
    expect(find.text('Wed 9 December'), findsOneWidget);
    expect(find.text('Wed 16 December'), findsOneWidget);
    expect(find.text('"Took two days to hear back at month end."'), findsOneWidget);
  });

  testWidgets("dashboard: greeting uses the vendor's short name", (tester) async {
    await pumpVendorApp(
      tester,
      overrides: [
        vendorIdentityProvider.overrideWithValue(
          const VendorIdentity(businessName: 'Acme Ltd', shortName: 'Acme', country: 'United Kingdom', currency: 'GBP'),
        ),
      ],
    );
    expect(find.text('Good evening, Acme'), findsOneWidget);
  });

  for (final (label, path) in [
    ('Edit your deal', Routes.deal),
    ('All 9 pools', Routes.pools),
    ('Reply (asked 9 hrs ago)', Routes.pool('pool-7')),
    ('Send a thank-you', Routes.pools),
    ('See payouts and holds', Routes.payouts),
  ]) {
    testWidgets('dashboard: "$label" goes to $path', (tester) async {
      final app = await pumpVendorApp(tester);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(app.router.state.uri.path, path);
    });
  }

  testWidgets('dashboard: board golden (computer)', (tester) async {
    await pumpVendorApp(tester, location: Routes.dashboard, size: desktop);
    await expectScreen(tester, 'dashboard');
  });

  testWidgets('dashboard: fits a phone without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.dashboard, size: phone);
    expect(tester.takeException(), isNull);
    expect(find.text('Good evening, Payflow'), findsOneWidget);
    await tester.drag(find.text('Good evening, Payflow'), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
