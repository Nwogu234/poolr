import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('A1 shows the figures and the queue, riskiest first', (tester) async {
    await pumpAdminApp(tester);
    expect(find.text('12 things waiting'), findsOneWidget);
    expect(find.text('£2,318'), findsOneWidget);
    expect(find.text('Kettle & Co vs Clearbooks'), findsOneWidget);
    expect(find.text('Cyber insurance'), findsOneWidget);
  });

  testWidgets('filter pills narrow the queue', (tester) async {
    await pumpAdminApp(tester);
    await tester.tap(find.text('Vetting 5'));
    await tester.pumpAndSettle();
    expect(find.text('Clearcall Ltd'), findsOneWidget);
    expect(find.text('Kettle & Co vs Clearbooks'), findsNothing);

    await tester.tap(find.text('Assigned to me 6'));
    await tester.pumpAndSettle();
    expect(find.text('Swiftsign Inc'), findsNothing);
    expect(find.text('Nimbus HR'), findsOneWidget);
  });

  testWidgets('country filter in the side menu narrows the queue', (tester) async {
    await pumpAdminApp(tester);
    await tester.tap(find.byTooltip('Choose a country'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('US').last);
    await tester.pumpAndSettle();
    expect(find.text('Swiftsign Inc'), findsOneWidget);
    expect(find.text('Clearcall Ltd'), findsNothing);
  });

  testWidgets('Open goes to the page for that kind of work', (tester) async {
    final app = await pumpAdminApp(tester);
    await tester.tap(find.bySemanticsLabel('Open Clearcall Ltd'));
    await tester.pumpAndSettle();
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.vetting);
  });

  testWidgets('side menu moves between pages', (tester) async {
    final app = await pumpAdminApp(tester);
    await tester.tap(find.text('Rules and countries'));
    await tester.pumpAndSettle();
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.rules);
  });

  testWidgets('narrow window puts the menu above the page', (tester) async {
    await pumpAdminApp(tester, size: const Size(700, 1200));
    expect(find.text('12 things waiting'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A1 meets tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
