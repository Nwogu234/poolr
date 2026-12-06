import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/features/disputes/dispute_data.dart';
import 'package:poolr_admin/src/providers.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

/// The board's case with a £1,200 hold, over the £500 second-approver limit.
final bigHold = DisputeCase(
  id: sampleDispute.id,
  country: sampleDispute.country,
  memberName: sampleDispute.memberName,
  vendorName: sampleDispute.vendorName,
  summary: sampleDispute.summary,
  events: [
    ...sampleDispute.events.take(3),
    const DisputeEvent(date: '4 Dec', who: 'Escalated', body: "£1,200 held from Clearbooks' payout."),
  ],
  aiSummary: sampleDispute.aiSummary,
  aiRecommendation: 'Claude recommends: partly upheld, refund £600.',
  aiReasons: sampleDispute.aiReasons,
  recommendedOutcome: DisputeOutcome.partlyUpheld,
  heldMinor: 120000,
  partRefundMinor: 60000,
  currency: 'GBP',
  record: sampleDispute.record,
);

void main() {
  testWidgets('A4 shows the timeline, Claude summary and the decision', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes);
    expect(find.text('Disputes · UK'), findsOneWidget);
    expect(find.text('Kettle & Co vs Clearbooks'), findsOneWidget);
    expect(find.text('What happened'), findsOneWidget);
    expect(find.text("Claude's summary and recommendation"), findsOneWidget);
    expect(find.textContaining('Their accountant sent the wrong file twice.', findRichText: true), findsOneWidget);
    expect(find.text('emails.pdf'), findsOneWidget);
    expect(find.text('Approve and send'), findsOneWidget);
    expect(
      find.textContaining('£240 back to Kettle & Co from the hold. £240 released to Clearbooks.', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('Strike 1, a warning. No fee change.', findRichText: true), findsOneWidget);
  });

  testWidgets('choosing an outcome updates the Money and Vendor record lines', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes);
    await tester.tap(find.bySemanticsLabel('Upheld · refund £480'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining(
        '£480 back to Kettle & Co from the hold. Nothing released to Clearbooks.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Strike 1, a warning.', findRichText: true), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Not upheld · release £480'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Nothing back to Kettle & Co. £480 released to Clearbooks.', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('No strike. No fee change.', findRichText: true), findsOneWidget);
    expect(find.text('Approve and send'), findsOneWidget);
  });

  testWidgets('tapping an attachment never opens a URL', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes);
    await tester.tap(find.bySemanticsLabel('Open support-log.csv'));
    await tester.pump();
    expect(find.text('Opens a short-lived secure link once connected'), findsOneWidget);
  });

  testWidgets('Approve and send tells both sides and goes back to the risk queue', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.disputes);
    await tester.enterText(find.byType(TextField), 'Most of the delay was Clearbooks.');
    await tester.tap(find.text('Approve and send'));
    await tester.pumpAndSettle();
    expect(find.text('Decision sent to both sides'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.queue);
  });

  testWidgets('over the second-approver limit the decision waits for a second admin', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes, overrides: [disputeProvider.overrideWithValue(bigHold)]);
    expect(find.text('Approve and send'), findsNothing);
    await tester.tap(find.text('Send for second approval'));
    await tester.pumpAndSettle();
    expect(find.text('Send for second approval'), findsNothing);
    expect(find.text('Waiting for a second approver'), findsNWidgets(2)); // notice + queue card title
    expect(find.text('Refund £600 to Kettle & Co · Clearbooks dispute · asked by Sam Okafor (you)'), findsOneWidget);
    expect(find.text('Someone else must approve this.'), findsNWidgets(3));
  });

  testWidgets('the requester never sees Approve on their own request', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes);
    expect(find.text('Release £1,240 to Ledgerly · payout · asked by Sam Okafor (you)'), findsOneWidget);
    expect(find.text('Someone else must approve this.'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget); // only on Clemence's request
    expect(find.bySemanticsLabel(RegExp('^Approve: Release')), findsNothing);
  });

  testWidgets("the vendor's own team never sees Approve", (tester) async {
    await pumpAdminApp(
      tester,
      location: Routes.disputes,
      overrides: [
        staffUserProvider.overrideWithValue(
          const StaffUser(id: 'staff_nimbus_ops', name: 'Ola Ade', role: 'Admin', email: 'ola@poolr.co.uk'),
        ),
      ],
    );
    expect(find.text('Approve'), findsOneWidget); // only on Sam's Ledgerly release
    expect(find.bySemanticsLabel(RegExp('^Approve: Refund')), findsNothing);
    expect(find.text('Someone else must approve this.'), findsOneWidget);
  });

  testWidgets('Approve asks "Confirm it\'s you" first, Reject asks nothing', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text("Confirm it's you"), findsOneWidget);
    expect(find.textContaining('sam@poolr.co.uk'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Approve'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.pump();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);
  });

  testWidgets('Reject marks the request rejected', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes);
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    expect(find.text("Confirm it's you"), findsNothing);
    expect(find.text('Rejected'), findsOneWidget);
  });

  testWidgets('narrow window stacks the columns', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes, size: const Size(700, 1600));
    expect(find.text('Decision'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A4 meets tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.disputes);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
