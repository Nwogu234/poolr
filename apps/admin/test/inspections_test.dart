import 'dart:ui' show CheckedState;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

Finder _scoreBox(String area) =>
    find.descendant(of: find.bySemanticsLabel(RegExp('Your score for $area')), matching: find.byType(EditableText));

void main() {
  testWidgets('A3 shows the draft scores, report and checks', (tester) async {
    await pumpAdminApp(tester, location: Routes.inspections);
    expect(find.text("Check and sign off Claude's draft"), findsOneWidget);
    expect(find.text('Inspections · Payflow Ltd · Q4 2026'), findsOneWidget);
    expect(find.text('Delivery on time'), findsOneWidget);
    expect(find.text('3 resolved, 0 upheld'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
    expect(find.text('Reply window ends Fri 19 Dec. Publishes after that.'), findsOneWidget);
    expect(find.textContaining('Q3 · Good · 74'), findsOneWidget);
  });

  testWidgets('changing a score recalculates the total and grade, clamped to the weight', (tester) async {
    await pumpAdminApp(tester, location: Routes.inspections);
    // 74 - 24 + 4 = 54: Requires improvement.
    await tester.enterText(_scoreBox('Delivery on time'), '4');
    await tester.pumpAndSettle();
    expect(find.text('54'), findsOneWidget);
    expect(find.text('Requires improvement'), findsOneWidget);

    // 99 is clamped to the weight of 25: 74 - 24 + 25 = 75, Good.
    await tester.enterText(_scoreBox('Delivery on time'), '99');
    await tester.pumpAndSettle();
    expect(find.text('25'), findsWidgets);
    expect(find.text('75'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);

    // Raise everything to the maximum: 100, Outstanding.
    for (final (area, w) in [
      ('Renewals and value', '20'),
      ('Disputes and fairness', '15'),
      ('Member feedback', '15'),
      ('Responsiveness', '15'),
      ('Clear listing', '10'),
    ]) {
      await tester.enterText(_scoreBox(area), w);
    }
    await tester.pumpAndSettle();
    expect(find.text('Outstanding'), findsOneWidget);

    // Letters are dropped; empty counts as 0.
    await tester.enterText(_scoreBox('Delivery on time'), 'ab');
    await tester.pumpAndSettle();
    expect(find.text('75'), findsOneWidget);
    await tester.enterText(_scoreBox('Renewals and value'), '0');
    await tester.enterText(_scoreBox('Disputes and fairness'), '0');
    await tester.enterText(_scoreBox('Member feedback'), '0');
    await tester.pumpAndSettle();
    expect(find.text('25'), findsWidgets);
    expect(find.text('Inadequate'), findsOneWidget);
  });

  testWidgets('evidence links and highlights show a SnackBar', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.inspections);
    await tester.tap(find.text('41 setups'));
    await tester.pump();
    expect(find.text('Opens a short-lived secure link once connected'), findsOneWidget);

    final highlight = find.semantics.byLabel(RegExp('first replies took 22 hours'));
    final node = highlight.evaluate().last;
    expect(node.getSemanticsData().flagsCollection.isLink, isTrue);
    tester.semantics.tap(highlight.last);
    await tester.pump();
    expect(find.text('Evidence: Reply times. Opens a short-lived secure link once connected'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('sign off needs all three ticks, then sends and goes to the queue', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await pumpAdminApp(tester, location: Routes.inspections);
    expect(
      tester.getSemantics(find.bySemanticsLabel('I have no link to this vendor')),
      matchesSemantics(
        label: 'I have no link to this vendor',
        hasCheckedState: true,
        isChecked: false,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('I opened the evidence for each score')),
      matchesSemantics(
        label: 'I opened the evidence for each score',
        hasCheckedState: true,
        isChecked: true,
        hasTapAction: true,
      ),
    );

    await tester.tap(find.text('Sign off and send to vendor'));
    await tester.pumpAndSettle();
    expect(find.text('Tick all three before you sign off.'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.inspections);

    await tester.tap(find.text('I have no link to this vendor'));
    await tester.pumpAndSettle();
    expect(find.text('Tick all three before you sign off.'), findsNothing);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('I have no link to this vendor'))
          .getSemanticsData()
          .flagsCollection
          .isChecked,
      CheckedState.isTrue,
    );

    await tester.tap(find.text('Sign off and send to vendor'));
    await tester.pumpAndSettle();
    expect(find.text('Signed off and sent to Payflow Ltd. They have until Fri 19 Dec to reply.'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.queue);
    handle.dispose();
  });

  testWidgets('narrow window stacks the columns', (tester) async {
    await pumpAdminApp(tester, location: Routes.inspections, size: const Size(700, 1600));
    expect(find.text('Trend'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A3 meets tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.inspections);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
