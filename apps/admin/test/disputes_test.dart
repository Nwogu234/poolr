import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/data/admin_api.dart';
import 'package:poolr_admin/src/data/fake_admin_api.dart';
import 'package:poolr_admin/src/features/disputes/dispute_data.dart';
import 'package:poolr_admin/src/features/disputes/disputes_fixtures.dart';
import 'package:poolr_admin/src/providers.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

/// Pumps A4 on a fake API with [extra] handlers; returns the fake to check
/// its calls.
Future<(TestAdmin, FakeAdminApi)> pumpDisputes(
  WidgetTester tester, {
  Map<String, FakeHandler> extra = const {},
  StaffUser? staff,
  Size size = const Size(1440, 1180),
}) async {
  final api = FakeAdminApi(extra: extra);
  final app = await pumpAdminApp(
    tester,
    location: Routes.disputes,
    size: size,
    overrides: [adminApiProvider.overrideWithValue(api), if (staff != null) staffUserProvider.overrideWithValue(staff)],
  );
  return (app, api);
}

List<Map<String, Object?>> callsTo(FakeAdminApi api, String fn) => [
  for (final (f, p) in api.calls)
    if (f == fn) p,
];

/// Throws [code] the first time, then answers with [then].
FakeHandler failOnce(String code, FakeHandler then) {
  var failed = false;
  return (p) {
    if (!failed) {
      failed = true;
      throw AdminApiException(code);
    }
    return then(p);
  };
}

FakeHandler fails(String code) =>
    (_) => throw AdminApiException(code);

Future<void> confirmCode(WidgetTester tester) async {
  expect(find.text("Confirm it's you"), findsOneWidget);
  await tester.enterText(find.byType(TextField).last, '123456');
  await tester.pump();
  await tester.tap(find.text('Confirm'));
  await tester.pumpAndSettle();
}

void main() {
  group('repository', () {
    test('maps the disputes row, names, timeline, Claude note and hold', () async {
      final api = FakeAdminApi();
      final d = (await DisputeRepository(api).loadCase())!;
      expect(d.id, 'dsp_kettle_clearbooks');
      expect(d.country, 'UK');
      expect(d.currency, 'GBP');
      expect(d.memberName, 'Kettle & Co');
      expect(d.vendorName, 'Clearbooks');
      expect(d.summary, startsWith('Escalated after 5 days without agreement.'));
      expect(d.heldMinor, 48000);
      expect(d.wantedFix, 'refund_this_month');
      expect(d.events, hasLength(4)); // Claude's ai event is not a timeline line
      expect(d.events[0].who, 'Pool started');
      expect(d.events[0].date, '10 Nov');
      expect(d.events[0].quoted, isFalse);
      expect(d.events[1].who, 'Kettle & Co');
      expect(d.events[1].quoted, isTrue);
      expect(d.events[1].attachment!.name, 'emails.pdf');
      expect(d.events[1].attachment!.path, 'dispute/dsp_kettle_clearbooks/emails.pdf');
      expect(d.events[2].who, 'Clearbooks');
      expect(d.claude!.summary, startsWith('The support log shows'));
      expect(d.claude!.recommendedOutcome, DisputeOutcome.partlyUpheld);
      expect(d.claude!.recommendedRefundMinor, 24000);
      expect(d.claude!.reasons, "Both sides caused some delay, but most of it was Clearbooks'.");
      expect(d.refundFor(DisputeOutcome.partlyUpheld), 24000);
      expect(d.refundFor(DisputeOutcome.upheld), 48000);
      expect(d.releaseFor(DisputeOutcome.notUpheld), 48000);

      expect(api.calls.first.$1, 'table:disputes');
      expect(api.calls.first.$2, {'status': 'escalated', 'order': 'decide_by', 'limit': 1});
      expect(callsTo(api, 'table:dispute_events').single, {'dispute_id': 'dsp_kettle_clearbooks', 'order': 'id'});
      expect(callsTo(api, 'table:businesses').single, {'id': 'biz_kettle'});
      expect(callsTo(api, 'table:vendors').single, {'id': 'ven_clearbooks'});
    });

    test('no escalated case gives null', () async {
      final api = FakeAdminApi(extra: {'table:disputes': (_) => <Object>[]});
      expect(await DisputeRepository(api).loadCase(), isNull);
    });

    test('a Claude note without the recommendation line is all summary', () {
      final c = ClaudeNote.parse('Just a summary.');
      expect(c.summary, 'Just a summary.');
      expect(c.recommendationLine, isNull);
      expect(c.recommendedOutcome, isNull);
    });

    test('maps the preview and the approval requests', () async {
      final repo = DisputeRepository(FakeAdminApi());
      final p = await repo.preview('dsp_kettle_clearbooks', DisputeOutcome.upheld, 48000, true);
      expect(
        (p.refundMinor, p.releasedMinor, p.upheld, p.pools, p.strikeNumber, p.isWarning),
        (48000, 0, 2, 64, 1, true),
      );
      expect(p.penaltyFeeBps, isNull);

      final rows = await repo.pendingApprovals();
      expect(rows.map((r) => r.id), ['apr_harlow', 'apr_ledgerly']);
      expect(rows[0].kind, ApprovalKind.refund);
      expect(rows[1].kind, ApprovalKind.release);
      expect(rows[0].amountMinor, 62000);
      expect(rows[0].requestedById, 'staff_clemence');
      expect(rows[0].status, ApprovalStatus.waiting);
      expect(rows[0].canBeApprovedBy('staff_nimbus_ops'), isFalse);
      expect(rows[1].canBeApprovedBy('staff_sam'), isFalse);
    });

    test('a decision that clears less than the asked refund waits for a second approver', () {
      expect(
        DisputeDecision.fromJson({
          'status': 'decided',
          'refund_minor': 0,
        }, requestedRefundMinor: 60000).waitingForSecondApprover,
        isTrue,
      );
      expect(
        DisputeDecision.fromJson({
          'status': 'decided',
          'refund_minor': 24000,
        }, requestedRefundMinor: 24000).waitingForSecondApprover,
        isFalse,
      );
    });
  });

  testWidgets('A4 shows the timeline, Claude summary and the decision', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes);
    expect(find.text('Disputes · UK'), findsOneWidget);
    expect(find.text('Kettle & Co vs Clearbooks'), findsOneWidget);
    expect(find.text('What happened'), findsOneWidget);
    expect(find.text("Claude's summary and recommendation"), findsOneWidget);
    expect(find.textContaining('Their accountant sent the wrong file twice.', findRichText: true), findsOneWidget);
    expect(find.text('emails.pdf'), findsOneWidget);
    expect(find.textContaining('Claude recommends: partly upheld, refund £240.', findRichText: true), findsOneWidget);
    expect(find.text('Approve and send'), findsOneWidget);
    expect(
      find.textContaining('£240 back to Kettle & Co from the hold. £240 released to Clearbooks.', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('Strike 1, a warning. No fee change.', findRichText: true), findsOneWidget);
  });

  testWidgets('shows a quiet loading line, then the case', (tester) async {
    final gate = Completer<Object?>();
    await pumpDisputes(tester, extra: {'table:disputes': (_) => gate.future});
    expect(find.text('Loading the case…'), findsOneWidget);
    expect(find.text('Kettle & Co vs Clearbooks'), findsNothing);
    gate.complete([sampleDisputeRow]);
    await tester.pumpAndSettle();
    expect(find.text('Loading the case…'), findsNothing);
    expect(find.text('Kettle & Co vs Clearbooks'), findsOneWidget);
  });

  testWidgets('a failed read shows a plain line and Try again reloads', (tester) async {
    await pumpDisputes(
      tester,
      extra: {
        'table:disputes': failOnce('NOT_ALLOWED', (_) => [sampleDisputeRow]),
      },
    );
    expect(find.text("You can't do this with your role, or your session has ended."), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Kettle & Co vs Clearbooks'), findsOneWidget);
  });

  testWidgets('choosing an outcome asks dispute_decision_preview and updates the lines', (tester) async {
    final (_, api) = await pumpDisputes(tester);
    expect(callsTo(api, 'dispute_decision_preview').last, {
      'p_dispute_id': 'dsp_kettle_clearbooks',
      'p_outcome': 'partly_upheld',
      'p_refund_minor': 24000,
      'p_give_strike': true,
    });

    await tester.tap(find.bySemanticsLabel('Upheld · refund £480'));
    await tester.pumpAndSettle();
    expect(callsTo(api, 'dispute_decision_preview').last, {
      'p_dispute_id': 'dsp_kettle_clearbooks',
      'p_outcome': 'upheld',
      'p_refund_minor': 48000,
      'p_give_strike': true,
    });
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
    expect(callsTo(api, 'dispute_decision_preview').last, {
      'p_dispute_id': 'dsp_kettle_clearbooks',
      'p_outcome': 'not_upheld',
      'p_refund_minor': 0,
      'p_give_strike': false,
    });
    expect(
      find.textContaining('Nothing back to Kettle & Co. £480 released to Clearbooks.', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('upheld rate 1 of 64 pools (2%). No strike. No fee change.', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Approve and send'), findsOneWidget);
  });

  testWidgets('tapping an attachment never opens a URL', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes);
    await tester.tap(find.bySemanticsLabel('Open support-log.csv'));
    await tester.pump();
    expect(find.text('Opens a short-lived secure link once connected'), findsOneWidget);
  });

  testWidgets('Approve and send calls decide_dispute, tells both sides and goes back to the risk queue', (
    tester,
  ) async {
    final (app, api) = await pumpDisputes(tester);
    await tester.enterText(find.byType(TextField), 'Most of the delay was Clearbooks.');
    await tester.tap(find.text('Approve and send'));
    await tester.pumpAndSettle();
    expect(callsTo(api, 'decide_dispute').single, {
      'p_dispute_id': 'dsp_kettle_clearbooks',
      'p_outcome': 'partly_upheld',
      'p_fix': 'refund_this_month',
      'p_refund_minor': 24000,
      'p_give_strike': true,
      'p_note': 'Most of the delay was Clearbooks.',
    });
    expect(find.text('Decision sent to both sides'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.queue);
  });

  testWidgets('Not upheld sends no refund, fix or strike', (tester) async {
    final (_, api) = await pumpDisputes(tester);
    await tester.tap(find.bySemanticsLabel('Not upheld · release £480'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'The listing was followed.');
    await tester.tap(find.text('Approve and send'));
    await tester.pumpAndSettle();
    final p = callsTo(api, 'decide_dispute').single;
    expect((p['p_outcome'], p['p_fix'], p['p_refund_minor'], p['p_give_strike']), ('not_upheld', null, 0, false));
  });

  testWidgets('a refund asks "Confirm it\'s you" when the server says REAUTH_REQUIRED, then retries', (tester) async {
    final (app, api) = await pumpDisputes(tester, extra: {'decide_dispute': failOnce('REAUTH_REQUIRED', sampleDecide)});
    await tester.enterText(find.byType(TextField), 'Most of the delay was Clearbooks.');
    await tester.tap(find.text('Approve and send'));
    await tester.pumpAndSettle();
    await confirmCode(tester);
    expect(callsTo(api, 'decide_dispute'), hasLength(2));
    expect(find.text('Decision sent to both sides'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.queue);
  });

  testWidgets('RATE_LIMITED shows plainly and the page stays', (tester) async {
    await pumpDisputes(tester, extra: {'decide_dispute': fails('RATE_LIMITED')});
    await tester.enterText(find.byType(TextField), 'Most of the delay was Clearbooks.');
    await tester.tap(find.text('Approve and send'));
    await tester.pumpAndSettle();
    expect(find.text("You've reached the limit of 20 money decisions an hour. Try again later."), findsOneWidget);
    expect(find.text('Approve and send'), findsOneWidget);
  });

  testWidgets('over the second-approver limit the decision waits for a second admin', (tester) async {
    // A £1,200 hold; Claude recommends £600 back, over the £500 limit.
    final approvals = [...sampleApprovalRows];
    final (_, api) = await pumpDisputes(
      tester,
      extra: {
        'dispute_decision_preview': (p) => {
          ...(samplePreview(p)! as Map<String, Object?>),
          'held_minor': 120000,
          'refund_minor': p['p_outcome'] == 'not_upheld' ? 0 : p['p_refund_minor'],
          'released_minor': 120000 - (p['p_outcome'] == 'not_upheld' ? 0 : p['p_refund_minor']! as int),
        },
        'table:dispute_events': (_) => [
          for (final e in sampleDisputeEvents)
            if (e['actor_role'] == 'ai')
              {...e, 'body': (e['body']! as String).replaceFirst('refund 24000', 'refund 60000')}
            else
              e,
        ],
        'decide_dispute': (p) {
          approvals.add({
            ...sampleApprovalRows.first,
            'id': 'apr_kettle',
            'amount_minor': p['p_refund_minor'],
            'requested_by': 'staff_sam',
            'created_at': '2026-12-06T10:00:00Z',
            'fixture_payee': 'Kettle & Co',
            'fixture_context': 'Clearbooks dispute',
            'fixture_requested_by_name': 'Sam Okafor',
            'fixture_vendor_team_staff_ids': <String>[],
          });
          return sampleDecide(p);
        },
        'table:approval_requests': (_) => approvals,
      },
    );
    expect(find.text('Approve and send'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Most of the delay was Clearbooks.');
    await tester.tap(find.text('Send for second approval'));
    await tester.pumpAndSettle();
    expect(callsTo(api, 'decide_dispute').single['p_refund_minor'], 60000);
    expect(find.text('Send for second approval'), findsNothing);
    expect(find.text('Waiting for a second approver'), findsNWidgets(2)); // notice + queue card title
    expect(find.text('Refund £600 to Kettle & Co · Clearbooks dispute · asked by Sam Okafor (you)'), findsOneWidget);
    expect(find.text('Someone else must approve this.'), findsNWidgets(2));
  });

  testWidgets('the requester never sees Approve on their own request', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes);
    expect(find.text('Release £1,240 to Ledgerly · payout · asked by Sam Okafor (you)'), findsOneWidget);
    expect(find.text('Someone else must approve this.'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget); // only on Clemence's request
    expect(find.bySemanticsLabel(RegExp('^Approve: Release')), findsNothing);
  });

  testWidgets("the vendor's own team never sees Approve", (tester) async {
    await pumpDisputes(
      tester,
      staff: const StaffUser(id: 'staff_nimbus_ops', name: 'Ola Ade', role: 'Admin', email: 'ola@poolr.co.uk'),
    );
    expect(find.text('Approve'), findsOneWidget); // only on Sam's Ledgerly release
    expect(find.bySemanticsLabel(RegExp('^Approve: Refund')), findsNothing);
    expect(find.text('Someone else must approve this.'), findsOneWidget);
  });

  testWidgets('Approve calls decide_approval; REAUTH_REQUIRED asks "Confirm it\'s you", then retries', (tester) async {
    final (_, api) = await pumpDisputes(
      tester,
      extra: {'decide_approval': failOnce('REAUTH_REQUIRED', disputesFixtures['decide_approval']!)},
    );
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sam@poolr.co.uk'), findsOneWidget);
    await confirmCode(tester);
    expect(callsTo(api, 'decide_approval'), [
      {'p_request_id': 'apr_harlow', 'p_approve': true},
      {'p_request_id': 'apr_harlow', 'p_approve': true},
    ]);
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);
    // Re-read after the write.
    expect(callsTo(api, 'table:approval_requests'), hasLength(2));
  });

  testWidgets('backing out of "Confirm it\'s you" leaves the request waiting', (tester) async {
    await pumpDisputes(tester, extra: {'decide_approval': fails('REAUTH_REQUIRED')});
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Approved'), findsNothing);
  });

  testWidgets('Approve shows SECOND_ADMIN_REQUIRED plainly', (tester) async {
    await pumpDisputes(tester, extra: {'decide_approval': fails('SECOND_ADMIN_REQUIRED')});
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Someone else must approve this.'), findsNWidgets(2)); // SnackBar + Ledgerly row
    expect(find.text('Approve'), findsOneWidget);
  });

  testWidgets('Approve shows RATE_LIMITED plainly', (tester) async {
    await pumpDisputes(tester, extra: {'decide_approval': fails('RATE_LIMITED')});
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text("You've reached the limit of 20 money decisions an hour. Try again later."), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
  });

  testWidgets('Reject calls decide_approval with p_approve false and marks it rejected', (tester) async {
    final (_, api) = await pumpDisputes(tester);
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    expect(find.text("Confirm it's you"), findsNothing);
    expect(callsTo(api, 'decide_approval').single, {'p_request_id': 'apr_harlow', 'p_approve': false});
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
