import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('computer: the sidebar lists every page and opens it', (tester) async {
    final app = await pumpVendorApp(tester);
    for (final label in [
      'Dashboard',
      'Deals and pricing',
      'Pools and members',
      'Payouts',
      'Inspections',
      'Disputes',
      'Vetting status',
      'Settings',
    ]) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.text('Poolr for vendors'), findsOneWidget);
    expect(find.text('Payflow Ltd · United Kingdom · GBP'), findsOneWidget);

    await tester.tap(find.text('Payouts').first);
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/payouts');
  });

  testWidgets('phone: Today, Pools, Payouts and More at the bottom, More opens Settings', (tester) async {
    final app = await pumpVendorApp(tester, size: phone, location: '/today');
    expect(find.byType(PoolrTabBar), findsOneWidget);
    expect(find.text('Poolr for vendors'), findsNothing);

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/settings');

    await tester.tap(find.text('Pools'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/pools');
  });

  testWidgets('sign-up and install pages sit outside the portal frame (no tabs)', (tester) async {
    // The sign-up board draws its own sidebar, so only the phone tabs are checked.
    final app = await pumpVendorApp(tester, location: '/sell/bank', size: phone);
    expect(find.byType(PoolrTabBar), findsNothing);
    await app.go('/install');
    expect(find.byType(PoolrTabBar), findsNothing);
  });
}
