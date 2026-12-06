import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/payouts/bank_check.dart';
import 'package:poolr_vendor/src/features/payouts/bank_check_fixtures.dart';
import 'package:poolr_vendor/src/features/payouts/payouts_data.dart';
import 'package:poolr_vendor/src/features/payouts/payouts_fixtures.dart';
import 'package:poolr_vendor/src/features/payouts/payouts_repository.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('board: tiles, schedule and cards for Payflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.payouts);

    expect(find.text('When you get paid'), findsOneWidget);
    expect(find.text('Next payout · Tue 9 December'), findsOneWidget);
    expect(find.text('£1,026.00'), findsWidgets);
    expect(find.text('On its way to Barclays ••4471'), findsOneWidget);
    expect(find.text('After that · Tue 16 December'), findsOneWidget);
    expect(find.text('£122.40'), findsWidgets);
    expect(find.text('Leeds Salons pool · see below'), findsOneWidget);
    expect(find.text('You have no strikes, so nothing is held back'), findsOneWidget);

    expect(find.text('Poolr fee (10%)'), findsOneWidget);
    expect(find.text('−£182.40'), findsOneWidget);
    expect(find.text('£1,641.60'), findsOneWidget);
    expect(find.text('Held until delivery'), findsWidgets);
    expect(find.text('Why £122.40 is held'), findsOneWidget);

    // Only the bank name and last 4 digits, never a full number.
    expect(find.text('Barclays ••4471 · Payflow Ltd'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d{5,}')), findsNothing);
    // Poolr's bank check said match: the only status that says confirmed.
    expect(find.text('Bank confirmed'), findsOneWidget);
    expect(find.textContaining('Verified'), findsNothing);
    expect(find.textContaining('Stripe'), findsNothing);

    await expectScreen(tester, 'payouts');
  });

  testWidgets('Mark setup done releases the held £122.40', (tester) async {
    await pumpVendorApp(tester, location: Routes.payouts);
    await tester.ensureVisible(find.text('Mark setup done'));
    await tester.tap(find.text('Mark setup done'));
    await tester.pumpAndSettle();

    expect(find.text('Leeds Salons pool · see below'), findsNothing);
    expect(find.text('Nothing held right now'), findsOneWidget);
    expect(find.text('£0.00'), findsNWidgets(2));
    // The row now shows Scheduled twice (16 Dec and 23 Dec).
    expect(find.text('Scheduled'), findsNWidgets(3));
    final button = tester.widget<InkWell>(
      find.ancestor(of: find.text('Mark setup done'), matching: find.byType(InkWell)),
    );
    expect(button.onTap, isNull);
  });

  testWidgets('links: message Glow Studio and see your inspection', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.payouts);
    await tester.ensureVisible(find.text('Message Glow Studio'));
    await tester.tap(find.text('Message Glow Studio'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.pool('pool-7'));

    await app.go(Routes.payouts);
    await tester.ensureVisible(find.text('See your inspection'));
    await tester.tap(find.text('See your inspection'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.inspections);

    await app.go(Routes.payouts);
    await tester.tap(find.text('Download statement (CSV)'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.payouts);
  });

  testWidgets('new vendor: 10% reserve tile and reserve column', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.payouts,
      setUp: (api, _) => registerPayoutsFixtures(api, sample: PayoutsSample.newVendor),
    );
    expect(find.text('New vendor reserve'), findsOneWidget);
    expect(find.text('£266.76'), findsOneWidget);
    expect(find.text('10% held for your first 90 days · released 29 December'), findsOneWidget);
    expect(find.text('£102.60 reserve'), findsOneWidget);
    expect(find.text('£923.40'), findsWidgets);
    expect(find.text('Poolr Protection Reserve'), findsNothing);
    await expectScreen(tester, 'payouts_new_vendor');
  });

  testWidgets('bank change: payouts paused for 3 days', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.payouts,
      setUp: (api, _) {
        registerPayoutsFixtures(api, sample: PayoutsSample.bankPaused);
        // Every bank change clears the bank check.
        registerBankCheckFixtures(api, status: 'needed');
      },
    );
    expect(find.text("Waiting for Poolr's bank check"), findsOneWidget);
    expect(find.text('Payouts paused until Tue 8 December while we check your new bank account.'), findsOneWidget);
    expect(find.text('Paused until Tue 8 December'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);
    expect(find.text('Lloyds ••2093 · Payflow Ltd'), findsOneWidget);
    expect(find.textContaining('Barclays'), findsNothing);
    await expectScreen(tester, 'payouts_bank_paused');
  });

  testWidgets('phone: no overflow in any state', (tester) async {
    for (final sample in PayoutsSample.values) {
      await pumpVendorApp(
        tester,
        location: Routes.payouts,
        size: phone,
        setUp: (api, _) => registerPayoutsFixtures(api, sample: sample),
      );
      expect(find.text('When you get paid'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  group('vendor_payouts mapping', () {
    test('Payflow: rows in board order, bank, hold and fee', () {
      final d = payoutsFromJson(
        payoutsSampleJson(PayoutsSample.payflow).cast<String, dynamic>(),
        accountHolder: 'Payflow Ltd',
      );
      expect(d.currency, 'GBP');
      expect(d.feePercent, 10);
      expect([for (final r in d.payouts) r.id], ['po-1209', 'po-1216', 'po-1223', 'po-1125']);
      expect(
        [for (final r in d.payouts) r.status],
        [PayoutStatus.sent, PayoutStatus.scheduled, PayoutStatus.heldUntilDelivery, PayoutStatus.paid],
      );
      expect(d.payouts.first.scheduledFor, DateTime(2025, 12, 9));
      expect(d.payouts.first.amountMinor, 102600);
      expect(d.bankAccount!.masked, 'Barclays ••4471');
      expect(d.bankAccount!.accountHolder, 'Payflow Ltd');
      expect(d.hold!.seatId, 'seat-glow-7');
      expect(d.hold!.memberName, 'Glow Studio');
      expect(d.hold!.poolId, 'pool-7');
      expect(d.heldUntilDeliveryMinor, 12240);
      expect(d.newVendorReserve, isNull);
      expect(d.pausedUntil, isNull);
      expect(d.strikeCount, 0);
    });

    test('new vendor: reserve per row and held so far', () {
      final d = payoutsFromJson(
        payoutsSampleJson(PayoutsSample.newVendor).cast<String, dynamic>(),
        accountHolder: 'Payflow Ltd',
      );
      expect(d.payouts.first.reserveMinor, 10260);
      expect(d.payouts.first.amountMinor, 92340);
      expect(d.newVendorReserve!.percent, 10);
      expect(d.newVendorReserve!.heldMinor, 26676);
      expect(d.newVendorReserve!.releaseOn.day, 29);
    });

    test('bank change: next scheduled payout paused, account being checked', () {
      final d = payoutsFromJson(
        payoutsSampleJson(PayoutsSample.bankPaused).cast<String, dynamic>(),
        accountHolder: 'Payflow Ltd',
      );
      expect(d.pausedUntil!.day, 8);
      expect(
        [for (final r in d.payouts) r.status],
        [PayoutStatus.paused, PayoutStatus.scheduled, PayoutStatus.heldUntilDelivery, PayoutStatus.paid],
      );
      expect(d.bankAccount!.masked, 'Lloyds ••2093');
    });

    test('nulls and missing fields do not crash', () {
      final d = payoutsFromJson({
        'next': null,
        'after': null,
        'bank': null,
        'held_until_delivery': null,
        'held_by_problem_reports_minor': 4500,
        'protection_reserve_minor': null,
        'new_vendor_reserve': null,
        'payouts_paused_until': null,
        'rows': null,
      }, accountHolder: 'Payflow Ltd');
      expect(d.payouts, isEmpty);
      expect(d.bankAccount, isNull);
      expect(d.hold, isNull);
      expect(d.feeBps, isNull);
      expect(d.heldByProblemReportsMinor, 4500);
      expect(d.currency, 'GBP');
    });
  });

  testWidgets('reads vendor_payouts for the signed-in vendor', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.payouts);
    expect(
      app.api.calls.where((c) => c.$2 == 'vendor_payouts').map((c) => c.$3),
      contains(equals({'p_vendor_id': sampleVendorId})),
    );
  });

  testWidgets('load failure shows the plain could-not-load card', (tester) async {
    await pumpVendorApp(tester, location: Routes.payouts, setUp: (api, _) => api.failRpc('vendor_payouts', 'NETWORK'));
    expect(find.text("We couldn't load this page"), findsOneWidget);
  });

  testWidgets('support role: only the owner and finance can see payouts', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.payouts,
      setUp: (api, _) {
        api.onRpc(
          'my_vendors',
          (_) => [
            {
              'vendor_id': sampleVendorId,
              'business_name': 'Payflow Ltd',
              'trading_name': 'Payflow',
              'country_code': 'GB',
              'currency': 'GBP',
              'status': 'approved',
              'role': 'support',
            },
          ],
        );
        api.failRpc('vendor_payouts', 'NOT_ALLOWED');
      },
    );
    expect(find.text('Only the owner and finance can see payouts.'), findsOneWidget);
    expect(find.text("We couldn't load this page"), findsNothing);
    expect(find.textContaining('£'), findsNothing);
    await expectScreen(tester, 'payouts_wire_not_allowed');
  });

  testWidgets('no bank account yet: the bank line is left out', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.payouts,
      setUp: (api, _) {
        api.onRpc('vendor_payouts', (_) => payoutsSampleJson(PayoutsSample.payflow)..['bank'] = null);
        registerBankCheckFixtures(api, status: 'no_bank');
      },
    );
    expect(find.textContaining('Barclays'), findsNothing);
    expect(find.textContaining('confirmed'), findsNothing);
    expect(find.textContaining('Stripe'), findsNothing);
    expect(find.text('On its way to your bank account'), findsOneWidget);
    expect(find.text('Bank account'), findsOneWidget);
    await expectScreen(tester, 'payouts_wire_no_bank');
  });

  group('bank check', () {
    for (final (status, wording, golden) in [
      ('needed', "Waiting for Poolr's bank check", 'payouts_wire_bank_check_needed'),
      ('no_match', "The bank name didn't match: please check your details", 'payouts_wire_bank_check_no_match'),
      ('close_match', "The bank name didn't match: please check your details", null),
      ('unavailable', "Your bank can't run the check: Poolr will contact you", 'payouts_wire_bank_check_unavailable'),
    ]) {
      testWidgets('$status: says "$wording", never confirmed', (tester) async {
        final app = await pumpVendorApp(
          tester,
          location: Routes.payouts,
          setUp: (api, _) => registerBankCheckFixtures(api, status: status),
        );
        expect(find.text(wording), findsOneWidget);
        expect(find.textContaining('confirmed'), findsNothing);
        expect(find.textContaining('Verified'), findsNothing);
        expect(find.text('Barclays ••4471 · Payflow Ltd'), findsOneWidget);
        expect(
          app.api.calls.where((c) => c.$2 == 'vendor_bank_check_status').map((c) => c.$3),
          contains(equals({'p_vendor_id': sampleVendorId})),
        );
        if (golden != null) await expectScreen(tester, golden);
      });
    }

    testWidgets('a refused or failed bank check read hides the line, the page still loads', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.payouts,
        setUp: (api, _) => api.failRpc('vendor_bank_check_status', 'NOT_ALLOWED'),
      );
      expect(find.text('Barclays ••4471 · Payflow Ltd'), findsOneWidget);
      expect(find.textContaining('confirmed'), findsNothing);
      expect(find.text("We couldn't load this page"), findsNothing);
    });

    test('status mapping and wording', () {
      expect(bankCheckStatusFrom('match'), BankCheckStatus.match);
      expect(bankCheckStatusFrom('close_match'), BankCheckStatus.closeMatch);
      expect(bankCheckStatusFrom('something_new'), isNull);
      expect(bankCheckStatusFrom(null), isNull);
      expect(bankCheckWording(BankCheckStatus.noBank), isNull);
      expect(bankCheckWording(BankCheckStatus.match), 'Bank confirmed');
      for (final s in BankCheckStatus.values.where((s) => s != BankCheckStatus.match)) {
        expect(bankCheckWording(s) ?? '', isNot(contains('confirmed')));
      }
    });
  });

  testWidgets('Mark setup done calls confirm_setup for the held seat', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.payouts);
    final reads = app.api.calls.where((c) => c.$2 == 'vendor_payouts').length;
    await tester.ensureVisible(find.text('Mark setup done'));
    await tester.tap(find.text('Mark setup done'));
    await tester.pumpAndSettle();
    expect(app.api.calls.where((c) => c.$2 == 'confirm_setup').map((c) => c.$3), [
      {'p_seat_id': 'seat-glow-7'},
    ]);
    // The page is read again after the change.
    expect(app.api.calls.where((c) => c.$2 == 'vendor_payouts').length, reads + 1);
  });

  testWidgets('Mark setup done refused: the reason is shown and nothing is released', (tester) async {
    await pumpVendorApp(tester, location: Routes.payouts, setUp: (api, _) => api.failRpc('confirm_setup', 'NOT_FOUND'));
    await tester.ensureVisible(find.text('Mark setup done'));
    await tester.tap(find.text('Mark setup done'));
    await tester.pumpAndSettle();
    expect(find.text("We couldn't mark setup done. Please try again."), findsOneWidget);
    expect(find.text('Leeds Salons pool · see below'), findsOneWidget);
    expect(find.text('Nothing held right now'), findsNothing);
    await expectScreen(tester, 'payouts_wire_setup_refused');
  });
}
