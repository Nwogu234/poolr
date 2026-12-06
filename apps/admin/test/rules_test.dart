import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/features/rules/rules_data.dart';
import 'package:poolr_admin/src/providers.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

const _size = Size(1440, 1900);

Finder _box(String label) => find.descendant(of: find.bySemanticsLabel(label), matching: find.byType(TextField));

Future<void> _type(WidgetTester tester, String label, String value) async {
  await tester.enterText(_box(label), value);
  await tester.pump();
}

Future<void> _confirmCode(WidgetTester tester) async {
  expect(find.text("Confirm it's you"), findsOneWidget);
  expect(find.textContaining('sam@poolr.co.uk'), findsOneWidget);
  await tester.enterText(find.widgetWithText(TextField, '6-digit code'), '123456');
  await tester.pump();
  await tester.tap(find.text('Confirm'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('A7 shows every card with the board values', (tester) async {
    await pumpAdminApp(tester, location: Routes.rules, staff: samAdmin, size: _size);
    for (final t in [
      'The numbers that run Poolr',
      'Poolr fee',
      'Member standing',
      'Grade brackets',
      'Strikes',
      'Pools and payouts',
      'Leaving and seats',
      'Missed payments',
      'Countries',
      'Change log',
      "Locked: deal ranking never uses price or Poolr's fee.",
      'Missed payment, lost chargeback',
      'Normal price',
      'One tier at a time',
      'On, only to a lower price',
      'Committed for the term',
      'Removed, account frozen until paid',
      'Banned',
      'Every 2 days',
      'Paused',
      'Held',
      'UK United Kingdom',
      'Sales tax, Stripe Tax',
      'EIN + state registry',
      'Setting up',
      '3 Dec · Payroll slots 2 → 3 · Clemence, approved by Sam',
      '28 Nov · US sales tax turned on · Sam, approved by Clemence',
      'Refunds and releases over this need a second admin',
    ]) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    final values = tester.widgetList<TextField>(find.byType(TextField)).map((f) => f.controller!.text).toList();
    expect(values.toSet(), {...sampleRules.allFields.map((f) => f.value), '£500'});
    expect(values.length, sampleRules.allFields.length + 1);
    expect(_box('Standard fee'), findsOneWidget);
  });

  testWidgets('second-admin limit box shows the provider value', (tester) async {
    await pumpAdminApp(
      tester,
      location: Routes.rules,
      staff: samAdmin,
      size: _size,
      overrides: [secondApproverLimitProvider.overrideWithValue(75000)],
    );
    expect(find.text('£750'), findsOneWidget);
  });

  testWidgets('Request approval with no edits asks for a change', (tester) async {
    await pumpAdminApp(tester, location: Routes.rules, staff: samAdmin, size: _size);
    await tester.tap(find.text('Request approval for changes'));
    await tester.pump();
    expect(find.text('Change a number first.'), findsOneWidget);
    expect(find.text("Confirm it's you"), findsNothing);
  });

  testWidgets('edits go through Confirm it\'s you and land in the change log as pending', (tester) async {
    await pumpAdminApp(tester, location: Routes.rules, staff: samAdmin, size: _size);
    await _type(tester, 'Standard fee', '11%');
    await _type(tester, 'Refunds and releases over this need a second admin', '£400');
    await tester.tap(find.text('Request approval for changes'));
    await tester.pumpAndSettle();
    await _confirmCode(tester);
    expect(find.text('Sent to another admin for approval'), findsOneWidget);
    expect(
      find.text(
        '6 Dec · Standard fee 10% → 11%, Refunds and releases over this need a second admin £500 → £400 · '
        'Sam Okafor, waiting for a second admin',
      ),
      findsOneWidget,
    );

    // Already requested: nothing new to send.
    await tester.tap(find.text('Request approval for changes'));
    await tester.pump();
    expect(find.text('Change a number first.'), findsOneWidget);
  });

  testWidgets('cancelling Confirm it\'s you sends nothing', (tester) async {
    await pumpAdminApp(tester, location: Routes.rules, staff: samAdmin, size: _size);
    await _type(tester, 'Outstanding fee', '6%');
    await tester.tap(find.text('Request approval for changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Sent to another admin for approval'), findsNothing);
    expect(find.textContaining('waiting for a second admin'), findsNothing);
  });

  testWidgets('+ Add a country says it is not built yet', (tester) async {
    await pumpAdminApp(tester, location: Routes.rules, staff: samAdmin, size: _size);
    await tester.tap(find.text('+ Add a country'));
    await tester.pump();
    expect(find.text('Adding a country is not built yet.'), findsOneWidget);
  });

  testWidgets('narrow window stacks the cards', (tester) async {
    await pumpAdminApp(tester, location: Routes.rules, staff: samAdmin, size: const Size(700, 1400));
    expect(find.text('The numbers that run Poolr'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A7 meets tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.rules, staff: samAdmin, size: _size);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
