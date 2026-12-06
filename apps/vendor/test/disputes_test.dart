import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/disputes/disputes_data.dart';
import 'package:poolr_vendor/src/features/disputes/disputes_fixtures.dart';
import 'package:poolr_vendor/src/features/disputes/disputes_repository.dart';
import 'package:poolr_vendor/src/features/disputes/disputes_screen.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

/// The board's example response, typed in the way a vendor would (real data
/// starts with an empty box and nothing chosen).
Future<void> fillBoardResponse(WidgetTester tester, {String option = 'Refund £4 and close it'}) async {
  await tester.tap(find.text(option));
  await tester.pump();
  await tester.enterText(
    find.byType(TextField),
    'Sorry, our billing counted a leaver twice. Refunded, and fixed for everyone.',
  );
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('real data: the reply box starts empty, nothing is chosen, and Send does nothing', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.disputes);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    final checkedOptions = tester.widgetList<Semantics>(
      find.byWidgetPredicate((w) => w is Semantics && w.properties.checked == true),
    );
    expect(checkedOptions, isEmpty);

    app.api.calls.clear();
    await tester.tap(find.text('Send response'));
    await tester.pumpAndSettle();
    expect(app.api.calls.where((c) => c.$2 == 'respond_dispute'), isEmpty);
    await expectScreen(tester, 'disputes_wire_start');

    // Picking an option alone is not enough; a message is needed too.
    await tester.tap(find.text('Refund £4 and close it'));
    await tester.pump();
    await tester.tap(find.text('Send response'));
    await tester.pumpAndSettle();
    expect(app.api.calls.where((c) => c.$2 == 'respond_dispute'), isEmpty);
  });

  testWidgets('shows the open dispute, its timeline, the record and closed cases', (tester) async {
    await pumpVendorApp(tester, location: Routes.disputes);

    expect(find.text('1 open dispute'), findsOneWidget);
    expect(find.text('York Cafés pool · Bean There Ltd'), findsOneWidget);
    expect(find.text('"Charged for 6 payslips, our plan covers 5"'), findsOneWidget);
    expect(find.text('Reply by Thu 10 Dec'), findsOneWidget);
    expect(find.text('3 Dec · Bean There Ltd'), findsOneWidget);
    expect(find.text('3 Dec · Poolr'), findsOneWidget);
    expect(find.text('invoice-nov.pdf'), findsOneWidget);
    expect(find.text('Refund £4 and close it'), findsOneWidget);
    expect(find.text('Explain and offer something else'), findsOneWidget);
    expect(find.text('Ask Poolr to decide'), findsOneWidget);
    expect(find.text('1 day'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('Strikes expire after 12 clean months.'), findsOneWidget);
    expect(find.textContaining('Wrong VAT rate', findRichText: true), findsOneWidget);
  });

  testWidgets('the response options are one choice, and sending locks the response', (tester) async {
    await pumpVendorApp(tester, location: Routes.disputes);

    bool checked(String title) => tester
        .widget<Semantics>(
          find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('$title.')),
        )
        .properties
        .checked!;

    expect(checked('Refund £4 and close it'), isFalse);
    expect(checked('Ask Poolr to decide'), isFalse);
    await tester.tap(find.text('Refund £4 and close it'));
    await tester.pump();
    expect(checked('Refund £4 and close it'), isTrue);

    await tester.tap(find.text('Ask Poolr to decide'));
    await tester.pump();
    expect(checked('Ask Poolr to decide'), isTrue);
    expect(checked('Refund £4 and close it'), isFalse);

    await tester.tap(find.text('Refund £4 and close it'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Refunded today.');
    await tester.pump();
    await tester.tap(find.text('Send response'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.readOnly, isTrue);
    expect(field.controller!.text, 'Refunded today.');
    // Options no longer change after sending.
    await tester.tap(find.text('Ask Poolr to decide'));
    await tester.pump();
    expect(checked('Refund £4 and close it'), isTrue);
  });

  testWidgets('golden: computer board', (tester) async {
    await pumpVendorApp(tester, location: Routes.disputes);
    await fillBoardResponse(tester);
    await expectScreen(tester, 'disputes');
  });

  testWidgets('golden: after Send response', (tester) async {
    await pumpVendorApp(tester, location: Routes.disputes);
    await fillBoardResponse(tester);
    await tester.tap(find.text('Send response'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'disputes_sent');
  });

  testWidgets('phone: renders without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.disputes, size: phone);
    expect(find.text('1 open dispute'), findsOneWidget);
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('wiring', () {
    List<Map<String, Object?>> rpcCalls(VendorTestApp app, String name) => [
      for (final (kind, n, args) in app.api.calls)
        if (kind == 'rpc' && n == name) args,
    ];

    Map<String, Object?> openCase(Map<String, Object?> changes) => {
      'dispute_id': sampleDisputeId,
      'case_number': 2041,
      'kind': 'member_problem',
      'status': 'open',
      'category': 'charged_wrongly',
      'business_name': 'Bean There Ltd',
      'pool_id': 'p_york_cafes',
      'pool_label': 'York Cafés pool',
      'product_name': 'Payflow Payroll',
      'created_at': '2026-12-03T09:00:00Z',
      'vendor_reply_due': '2026-12-10T17:00:00Z',
      'decide_by': null,
      'outcome': null,
      'held_minor': 3800,
      ...changes,
    };

    test('repository maps vendor_disputes, the record and the events into the page', () async {
      final api = FakePoolrApi();
      registerDisputesFixtures(api);
      api.table('dispute_events', [
        ...(await api.select('dispute_events', columns: DisputesRepository.eventColumns)),
        {
          'id': 9103,
          'dispute_id': sampleDisputeId,
          'actor_role': 'ai',
          'body': 'Staff-only note',
          'evidence': <String>[],
          'created_at': '2026-12-03T10:00:00Z',
        },
        {
          'id': 9104,
          'dispute_id': sampleDisputeId,
          'actor_role': 'vendor',
          'body': 'Looking into it.',
          'evidence': <String>[],
          'created_at': '2026-12-04T10:00:00Z',
        },
      ]);
      api.calls.clear();

      final page = await DisputesRepository(api).load(vendorId: sampleVendorId, vendorName: 'Payflow Ltd');

      expect(rpcNames(api), ['vendor_disputes', 'vendor_dispute_record']);
      for (final (kind, _, args) in api.calls.where((c) => c.$1 == 'rpc')) {
        expect(kind, 'rpc');
        expect(args, {'p_vendor_id': sampleVendorId});
      }
      final select = api.calls.singleWhere((c) => c.$1 == 'select');
      expect(select.$2, 'dispute_events');
      expect(select.$3, {'columns': DisputesRepository.eventColumns, 'dispute_id': sampleDisputeId});

      final d = page.open.single;
      expect(d.id, sampleDisputeId);
      expect(d.poolName, 'York Cafés pool');
      expect(d.businessName, 'Bean There Ltd');
      expect(d.details, '"Charged for 6 payslips, our plan covers 5"');
      expect(d.vendorReplyDue, DateTime.utc(2026, 12, 10, 17).toLocal());
      expect(d.heldMinor, 3800);
      expect(d.refundMinor, 400);
      expect(d.currency, 'GBP');
      expect(d.wantedFix, DisputeFix.refundThisMonth);
      expect(d.canRespond, isTrue);
      expect([for (final e in d.events) e.actorRole], ['member', 'system', 'vendor']);
      expect([for (final e in d.events) e.actorName], ['Bean There Ltd', 'Poolr', 'Payflow Ltd']);
      expect(d.events.first.evidence, ['u_bean_there_owner/invoice-nov.pdf']);
      expect(d.events.any((e) => e.body == 'Staff-only note'), isFalse);

      expect(page.record.strikes, 0);
      expect(page.record.upheldRatePct, 0);
      expect(page.record.resolvedByYou, 3);
      expect(page.record.medianDaysToFix, 1.0);
      expect(
        [for (final c in page.closed) '${c.month} ${c.title} ${c.outcome}'],
        [
          'Oct Late setup, Leeds Resolved by you',
          'Aug Wrong VAT rate Resolved by you',
          'Jul Login issue Resolved by you',
        ],
      );
    });

    test('repository reads title, wanted_fix, currency and refund_asked_minor', () {
      VendorDispute map(Map<String, Object?> j) =>
          DisputesRepository.disputeFromJson(openCase(j), events: const [], currency: 'GBP');

      final d = map({
        'title': 'Wrong VAT rate',
        'wanted_fix': 'leave_free',
        'currency': 'EUR',
        'refundable_minor': 4560,
        'refund_asked_minor': 1200,
      });
      expect(d.details, 'Wrong VAT rate');
      expect(d.wantedFix, DisputeFix.leaveFree);
      expect(d.currency, 'EUR');
      // What the member asked back, not everything they paid or the hold.
      expect(d.refundMinor, 1200);
      expect(d.heldMinor, 3800);

      expect(map({'wanted_fix': 'give_what_promised'}).wantedFix, DisputeFix.giveWhatPromised);
      expect(map({'wanted_fix': 'refund_this_month'}).wantedFix, DisputeFix.refundThisMonth);

      // Null, blank or unknown values fall back.
      final empty = map({
        'title': '  ',
        'wanted_fix': 'something_new',
        'currency': null,
        'refundable_minor': 4560,
        'refund_asked_minor': null,
      });
      expect(empty.details, 'Charged wrongly');
      expect(empty.wantedFix, isNull);
      expect(empty.currency, 'GBP');
      // Another fix was asked for: no amount, even when something is refundable.
      expect(empty.refundMinor, isNull);
      expect(map({'currency': ''}).currency, 'GBP');
      expect(map({'refund_asked_minor': 0}).refundMinor, 0);
    });

    test('closed cases use the title, else the category', () {
      ClosedDispute closed(Map<String, Object?> j) =>
          DisputesRepository.closedFromJson(openCase({'status': 'decided', ...j}));
      expect(closed({'title': 'Login issue'}).title, 'Login issue');
      expect(closed({'title': null, 'category': 'poor_support'}).title, 'Poor support');
      expect(closed({'title': null, 'kind': 'vendor_removal'}).title, 'Removal request');
    });

    testWidgets('a case in euros shows and sends the asked amount in euros', (tester) async {
      final app = await pumpVendorApp(
        tester,
        location: Routes.disputes,
        setUp: (api, _) => api.onRpc(
          'vendor_disputes',
          (_) => [
            openCase({
              'title': 'Charged twice',
              'wanted_fix': 'refund_this_month',
              'currency': 'EUR',
              'refundable_minor': 9100,
              'refund_asked_minor': 4550,
            }),
          ],
        ),
      );
      expect(find.text('Charged twice'), findsOneWidget);
      expect(find.text('Refund €45.50 and close it'), findsOneWidget);
      expect(find.text('Refund £4 and close it'), findsNothing);

      await fillBoardResponse(tester, option: 'Refund €45.50 and close it');
      app.api.calls.clear();
      await tester.tap(find.text('Send response'));
      await tester.pumpAndSettle();
      expect(rpcCalls(app, 'respond_dispute'), [
        {
          'p_dispute_id': sampleDisputeId,
          'p_action': 'refund_and_close',
          'p_body': 'Sorry, our billing counted a leaver twice. Refunded, and fixed for everyone.',
          'p_refund_minor': 4550,
        },
      ]);
    });

    test('repository handles missing amounts, titles and outcomes', () {
      final d = DisputesRepository.disputeFromJson(
        openCase({'held_minor': null, 'vendor_reply_due': null, 'kind': 'vendor_removal', 'status': 'escalated'}),
        events: const [],
      );
      expect(d.heldMinor, isNull);
      expect(d.refundMinor, isNull);
      expect(d.vendorReplyDue, isNull);
      expect(d.details, 'Removal request');
      expect(d.canRespond, isFalse);

      expect(DisputesRepository.disputeFromJson(openCase({}), events: const []).details, 'Charged wrongly');
      expect(DisputesRepository.disputeFromJson(openCase({}), events: const []).refundMinor, isNull);
      expect(DisputesRepository.disputeFromJson(openCase({}), events: const []).wantedFix, isNull);
      expect(DisputesRepository.disputeFromJson(openCase({}), events: const [], currency: 'EUR').currency, 'EUR');

      ClosedDispute closed(Map<String, Object?> j) =>
          DisputesRepository.closedFromJson(openCase({'created_at': '2026-09-02T10:00:00Z', ...j}));
      expect(closed({'status': 'decided', 'outcome': 'upheld'}).outcome, 'Upheld');
      expect(closed({'status': 'decided', 'outcome': 'partly_upheld'}).outcome, 'Partly upheld');
      expect(closed({'status': 'decided', 'outcome': 'not_upheld'}).outcome, 'Not upheld');
      expect(closed({'status': 'withdrawn'}).outcome, 'Withdrawn');
      expect(closed({'status': 'decided'}).month, 'Sep');

      final record = DisputesRepository.recordFromJson({'median_days_to_fix': null});
      expect(record.medianDaysToFix, isNull);
      expect(record.strikes, 0);
    });

    testWidgets('a failed load shows the plain failure card', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.disputes,
        setUp: (api, _) => api.failRpc('vendor_disputes', 'UNKNOWN'),
      );
      expect(find.text("We couldn't load this page"), findsOneWidget);
    });

    testWidgets('never shows staff-only ai events', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.disputes,
        setUp: (api, _) => api.table('dispute_events', [
          {
            'id': 9109,
            'dispute_id': sampleDisputeId,
            'actor_role': 'ai',
            'body': 'Claude thinks the vendor is right.',
            'evidence': <String>[],
            'created_at': '2026-12-04T09:00:00Z',
          },
        ]),
      );
      expect(find.textContaining('Claude thinks'), findsNothing);
    });

    for (final (title, wire, extra) in [
      ('Refund £4 and close it', 'refund_and_close', <String, Object?>{'p_refund_minor': 400}),
      ('Explain and offer something else', 'offer', <String, Object?>{'p_offer_fix': 'give_what_promised'}),
      ('Ask Poolr to decide', 'ask_poolr', <String, Object?>{}),
    ]) {
      testWidgets('Send response with "$title" calls respond_dispute($wire)', (tester) async {
        final app = await pumpVendorApp(tester, location: Routes.disputes);
        await tester.tap(find.text(title));
        await tester.pump();
        await tester.enterText(find.byType(TextField), '  Sorted, thanks.  ');
        await tester.pump();
        app.api.calls.clear();
        await tester.tap(find.text('Send response'));
        await tester.pumpAndSettle();

        expect(rpcCalls(app, 'respond_dispute'), [
          {'p_dispute_id': sampleDisputeId, 'p_action': wire, 'p_body': 'Sorted, thanks.', ...extra},
        ]);
        // The page is read again after the answer.
        expect(rpcCalls(app, 'vendor_disputes'), hasLength(1));
        expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
      });
    }

    testWidgets('a refused response shows the safety message and can be sent again', (tester) async {
      final app = await pumpVendorApp(
        tester,
        location: Routes.disputes,
        setUp: (api, _) => api.failRpc('respond_dispute', 'COMMENT_HAS_PAYMENT_DETAILS', hint: 'Backend words'),
      );
      await fillBoardResponse(tester);
      await tester.tap(find.text('Send response'));
      await tester.pumpAndSettle();
      expect(find.text("For your safety, comments can't include card or bank details."), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isFalse);
      await expectScreen(tester, 'disputes_wire_send_error');

      app.api.onRpc('respond_dispute', (_) => {'status': 'escalated'});
      await tester.tap(find.text('Send response'));
      await tester.pumpAndSettle();
      expect(find.text("For your safety, comments can't include card or bank details."), findsNothing);
    });

    test('other refusals use the hint, or a plain sentence', () {
      expect(
        respondErrorText(const PoolrRpcException('INVALID_INPUT', hint: 'Enter the refund.')),
        'Enter the refund.',
      );
      expect(respondErrorText(const PoolrRpcException('UNKNOWN')), "We couldn't send your response. Please try again.");
      expect(
        respondErrorText(const PoolrRpcException('WRONG_STATE')),
        'This case has moved on. Refresh the page to see where it is.',
      );
    });

    testWidgets('opening a file asks for a short signed link in the evidence bucket', (tester) async {
      final opened = <Uri>[];
      await pumpVendorApp(
        tester,
        location: Routes.disputes,
        overrides: [disputeEvidenceOpenerProvider.overrideWithValue((uri) async => opened.add(uri))],
      );
      await tester.tap(find.text('invoice-nov.pdf'));
      await tester.pumpAndSettle();
      expect(opened, [Uri.parse('https://fake.local/evidence/u_bean_there_owner/invoice-nov.pdf?expires=60')]);
    });

    test("evidence links open only over https on Poolr's own storage host", () {
      const host = 'abc.supabase.co';
      expect(
        evidenceLinkAllowed(Uri.parse('https://abc.supabase.co/storage/v1/object/sign/evidence/a.pdf'), host),
        isTrue,
      );
      expect(evidenceLinkAllowed(Uri.parse('http://abc.supabase.co/a.pdf'), host), isFalse);
      expect(evidenceLinkAllowed(Uri.parse('https://evil.example/a.pdf'), host), isFalse);
      expect(evidenceLinkAllowed(Uri.parse('https://abc.supabase.co.evil.example/a.pdf'), host), isFalse);
      expect(evidenceLinkAllowed(Uri.parse('javascript:alert(1)'), host), isFalse);
      expect(evidenceLinkAllowed(Uri.parse('https://abc.supabase.co/a.pdf'), ''), isFalse);
    });

    testWidgets('golden: no disputes yet', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.disputes,
        setUp: (api, _) {
          api.onRpc('vendor_disputes', (_) => <Object?>[]);
          api.onRpc(
            'vendor_dispute_record',
            (_) => {'strikes': 0, 'upheld': 0, 'pools': 0, 'upheld_rate_pct': 0, 'resolved_by_you': 0},
          );
        },
      );
      expect(find.text('0 open disputes'), findsOneWidget);
      expect(find.text('No closed cases yet.'), findsOneWidget);
      expect(find.text('–'), findsOneWidget);
      expect(find.text('Your response'), findsNothing);
      await expectScreen(tester, 'disputes_wire_empty');
    });

    testWidgets('golden: a case with Poolr has no response', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.disputes,
        setUp: (api, _) => api.onRpc(
          'vendor_disputes',
          (_) => [
            openCase({'status': 'escalated'}),
          ],
        ),
      );
      expect(find.text('Poolr is deciding'), findsOneWidget);
      expect(find.text('Your response'), findsNothing);
      await expectScreen(tester, 'disputes_wire_escalated');
    });

    testWidgets('golden: no amount asked, so no refund amount', (tester) async {
      final app = await pumpVendorApp(
        tester,
        location: Routes.disputes,
        setUp: (api, _) => api.onRpc(
          'vendor_disputes',
          (_) => [
            openCase({'held_minor': null}),
          ],
        ),
      );
      expect(find.text('Refund and close it'), findsOneWidget);
      expect(find.textContaining('£0'), findsNothing);
      await expectScreen(tester, 'disputes_wire_no_amount');

      await fillBoardResponse(tester, option: 'Refund and close it');
      await tester.tap(find.text('Send response'));
      await tester.pumpAndSettle();
      expect(rpcCalls(app, 'respond_dispute').single.containsKey('p_refund_minor'), isFalse);
    });
  });
}

List<String> rpcNames(FakePoolrApi api) => [
  for (final (kind, name, _) in api.calls)
    if (kind == 'rpc') name,
];
