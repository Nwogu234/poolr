import 'dart:ui' show CheckedState;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('A2 shows the checklist, summary, category and decision', (tester) async {
    await pumpAdminApp(tester, location: Routes.vetting);
    expect(find.text("Review Clearcall's application"), findsOneWidget);
    expect(find.text('Vetting · Clearcall Ltd · UK'), findsOneWidget);
    expect(find.text('Pass'), findsNWidgets(4));
    expect(find.text('You check'), findsNWidgets(2));
    expect(find.text('Missing'), findsOneWidget);
    expect(find.text('Not in the listing'), findsOneWidget);
    expect(find.textContaining('Small UK business phone provider'), findsOneWidget);
    expect(find.text('Claude can be wrong. Open the evidence before deciding.'), findsOneWidget);
    expect(find.text('Category: business phones'), findsOneWidget);
    expect(find.text("Please add your support hours to the listing. Then we'll list you."), findsOneWidget);
  });

  testWidgets('evidence links show a snackbar, not a real link', (tester) async {
    await pumpAdminApp(tester, location: Routes.vetting);
    await tester.tap(find.bySemanticsLabel('Stripe ID and selfie, evidence for Director matches ID'));
    await tester.pump();
    expect(find.text('Opens a short-lived secure link once connected'), findsOneWidget);
  });

  testWidgets('decision radios: Ask is selected first, taps change it', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.vetting);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Ask for something first')).flagsCollection.isChecked,
      CheckedState.isTrue,
    );
    await tester.tap(find.text('Approve and list'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Approve and list')).flagsCollection.isChecked,
      CheckedState.isTrue,
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Ask for something first')).flagsCollection.isChecked,
      isNot(CheckedState.isTrue),
    );
    handle.dispose();
  });

  testWidgets('Send to Clearcall confirms and goes back to the risk queue', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.vetting);
    await tester.enterText(find.byType(TextField), 'Please add support hours.');
    await tester.tap(find.text('Send to Clearcall'));
    await tester.pumpAndSettle();
    expect(find.text('Sent to Clearcall: Ask for something first.'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.queue);
  });

  testWidgets('asking with an empty note is stopped', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.vetting);
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Send to Clearcall'));
    await tester.pumpAndSettle();
    expect(find.text('Add a note for Clearcall first.'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.vetting);
  });

  testWidgets('narrow window stacks the columns', (tester) async {
    await pumpAdminApp(tester, location: Routes.vetting, size: const Size(700, 1600));
    expect(find.text('Decision'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A2 meets tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.vetting);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
