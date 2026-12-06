import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_vendor/src/features/inspections/inspection_data.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

/// Board V6 is taller than the other computer boards.
const board = Size(1440, 1240);

void main() {
  testWidgets('shows the draft report, scores and right to reply', (tester) async {
    await pumpVendorApp(tester, location: Routes.inspections, size: board);
    expect(find.text('Inspections · Q4 2026'), findsOneWidget);
    expect(find.text('Your draft inspection report'), findsOneWidget);
    expect(find.textContaining('Friday 19 December', findRichText: true), findsOneWidget);
    expect(find.text('74'), findsOneWidget);
    expect(find.text('of 100'), findsOneWidget);
    expect(find.text('Good is 60 to 84. Outstanding is 85 and above.'), findsOneWidget);
    for (final area in ['Delivery on time', 'Renewals and value', 'Responsiveness', 'Clear listing']) {
      expect(find.text(area), findsOneWidget);
    }
    expect(find.text('22 hrs first reply'), findsOneWidget);
    expect(find.text('No upheld disputes this quarter.'), findsOneWidget);
    expect(find.text('3 members said onboarding emails were confusing.'), findsOneWidget);
    expect(find.text('Next inspection: March 2027'), findsOneWidget);
    expect(find.text(InspectionReply.sampleReply), findsOneWidget);
  });

  testWidgets('Listing check opens Deals and pricing', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.inspections, size: board);
    await tester.tap(find.text('Listing check'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.deal);
  });

  testWidgets('reply choices work locally, Send reply locks the reply', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.inspections, size: board);
    InspectionReply reply() => app.container.read(inspectionReplyProvider);

    await tester.tap(find.text('Missing context'));
    await tester.pump();
    expect(reply().kind, ReplyKind.missingContext);

    await tester.tap(find.text('Show my reply under the published report'));
    await tester.pump();
    expect(reply().showPublic, isFalse);

    await tester.enterText(find.byType(TextField), 'New reply');
    expect(reply().text, 'New reply');

    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(reply().status, ReplyStatus.replied);
    expect(app.router.state.uri.path, Routes.inspections);

    await tester.tap(find.text('General comment'));
    await tester.pump();
    expect(reply().kind, ReplyKind.missingContext);
  });

  testWidgets('No changes, publish as it is accepts the report', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.inspections, size: board);
    await tester.tap(find.text('No changes, publish as it is'));
    await tester.pumpAndSettle();
    expect(app.container.read(inspectionReplyProvider).status, ReplyStatus.accepted);
  });

  testWidgets('fits a phone without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.inspections, size: phone);
    expect(find.text('Your draft inspection report'), findsOneWidget);
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('golden: board V6', (tester) async {
    await pumpVendorApp(tester, location: Routes.inspections, size: board);
    await expectScreen(tester, 'inspection');
  });

  testWidgets('golden: after Send reply', (tester) async {
    await pumpVendorApp(tester, location: Routes.inspections, size: board);
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'inspection_sent');
  });
}
