import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

void main() {
  String path(TestAdmin app) => app.router.routerDelegate.currentConfiguration.uri.path;

  testWidgets('A5 shows vendors, slots, demand and connect pools', (tester) async {
    await pumpAdminApp(tester, location: Routes.vendors);
    expect(find.text('Vendors and categories'), findsOneWidget);
    expect(find.text('Payflow Ltd'), findsOneWidget);
    expect(find.text('UK · US'), findsOneWidget);
    expect(find.text('Outstanding'), findsOneWidget);
    expect(find.text('Requires improvement'), findsOneWidget);
    expect(find.text('Vetted'), findsOneWidget);
    expect(find.text('–'), findsOneWidget);
    expect(find.text('7%'), findsOneWidget);
    expect(find.text('Category slots · UK'), findsOneWidget);
    expect(find.text('3 of 4'), findsOneWidget);
    expect(find.textContaining('Cyber insurance · 38 searches, 2 member pools'), findsOneWidget);
    expect(find.textContaining('Bookkeeping, US · 17 pledges'), findsOneWidget);
    expect(find.text('Tallyroll'), findsOneWidget);
  });

  testWidgets('country filter narrows the vendor list', (tester) async {
    await pumpAdminApp(tester, location: Routes.vendors);
    await tester.tap(find.byTooltip('Choose a country'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('US').last);
    await tester.pumpAndSettle();
    expect(find.text('Ledgerly'), findsOneWidget);
    expect(find.text('Payflow Ltd'), findsNothing);
    expect(find.text('Brightline'), findsNothing);

    await tester.tap(find.byTooltip('Choose a country'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UK').last);
    await tester.pumpAndSettle();
    expect(find.text('Ledgerly'), findsOneWidget);
    expect(find.text('Payflow Ltd'), findsOneWidget);
    expect(find.text('Brightline'), findsOneWidget);
  });

  testWidgets('Change slots goes to Rules and countries (admins)', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.vendors, staff: samAdmin);
    await tester.tap(find.text('Change slots'));
    await tester.pumpAndSettle();
    expect(path(app), Routes.rules);
  });

  testWidgets('Invite Tallyroll to apply goes to Vetting', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.vendors);
    await tester.tap(find.text('Invite Tallyroll to apply'));
    await tester.pumpAndSettle();
    expect(path(app), Routes.vetting);
  });

  testWidgets('Invite vendors to apply gives feedback and stays on the page', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.vendors);
    await tester.tap(find.text('Invite vendors to apply'));
    await tester.pump();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(path(app), Routes.vendors);
  });

  testWidgets('narrow window stacks the cards', (tester) async {
    await pumpAdminApp(tester, location: Routes.vendors, size: const Size(700, 1800));
    expect(find.text('Listed vendors'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Demand with no vendor')).dy,
      greaterThan(tester.getTopLeft(find.text('Listed vendors')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('A5 meets tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.vendors);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
