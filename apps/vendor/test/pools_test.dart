import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/pools/pools_data.dart';
import 'package:poolr_vendor/src/features/pools/pools_repository.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

const _draft = "Yes. Send us your Sage export and we'll do the import for you before 11 Dec. No charge.";
const _blockedMessage = "For your safety, comments can't include card or bank details.";

/// The page as on board V4: the vendor has typed the draft into the open
/// pool's reply box (real data starts with the box empty).
Future<VendorTestApp> _pumpPools(
  WidgetTester tester, {
  String location = Routes.pools,
  Size size = desktop,
  void Function(FakePoolrApi api, FakeAuthRepository auth)? setUp,
}) async {
  final app = await pumpVendorApp(tester, location: location, size: size, setUp: setUp);
  final box = find.byType(TextField);
  if (box.evaluate().length == 1) {
    await tester.enterText(box, _draft);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }
  return app;
}

void main() {
  testWidgets('computer: the board as designed, with Pool 7 open', (tester) async {
    await _pumpPools(tester, location: Routes.pools);
    expect(find.text('Payflow Payroll: 9 pools, 38 businesses'), findsOneWidget);
    expect(find.text('Payflow Payroll · 9 pools'), findsOneWidget);
    expect(find.text('Payflow Pensions · 2 pools'), findsOneWidget);
    for (final chip in ['All 9', 'Need a reply 1', 'Forming 2', 'Renewing soon 1']) {
      expect(find.text(chip), findsOneWidget);
    }
    expect(find.text('Question waiting'), findsOneWidget);
    expect(find.text('Renewing in 14 days'), findsOneWidget);
    expect(find.text('Showing 6 of 9'), findsOneWidget);
    expect(find.text('Pool 7 · Leeds Salons · 4 of 5 · £34 each'), findsOneWidget);
    expect(find.text('1 more and everyone drops to £30'), findsOneWidget);
    expect(find.text(_draft), findsOneWidget);
    // The draft in the box is not posted yet, and members' questions are never pinnable.
    expect(find.text('Pin'), findsNothing);
    await expectScreen(tester, 'pools');
  });

  testWidgets('real data: the reply box starts empty and Send stays off until the vendor types', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.pools);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    expect(find.text(_draft), findsNothing);
    await expectScreen(tester, 'pools_wire_reply_empty');
    await tester.tap(find.text('Reply to the pool'));
    await tester.pumpAndSettle();
    expect(app.api.calls.where((c) => c.$2 == 'vendor_post_comment'), isEmpty);

    await tester.enterText(find.byType(TextField), 'Happy to help.');
    await tester.pump();
    await tester.tap(find.text('Reply to the pool'));
    await tester.pumpAndSettle();
    expect(app.api.calls.where((c) => c.$2 == 'vendor_post_comment').single.$3['p_body'], 'Happy to help.');
  });

  testWidgets('filters and product tabs narrow the table', (tester) async {
    await _pumpPools(tester, location: Routes.pools);
    await tester.tap(find.text('Forming 2'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bright Dental'), findsOneWidget);
    expect(find.textContaining('Manchester Gyms'), findsOneWidget);
    expect(find.textContaining('Harrogate Vets'), findsNothing);
    expect(find.text('Showing 2 of 2'), findsOneWidget);

    await tester.tap(find.text('Need a reply 1'));
    await tester.pumpAndSettle();
    expect(find.text('Question waiting'), findsOneWidget);
    expect(find.text('All good'), findsNothing);

    await tester.tap(find.text('Payflow Pensions · 2 pools'));
    await tester.pumpAndSettle();
    expect(find.text('Payflow Pensions: 2 pools, 7 businesses'), findsOneWidget);
    expect(find.text('All 2'), findsOneWidget);
    expect(find.textContaining('Leeds Dentists'), findsOneWidget);
    expect(find.textContaining('York Vets'), findsOneWidget);
  });

  testWidgets('Show all lists the 3 other pools', (tester) async {
    await _pumpPools(tester, location: Routes.pools);
    expect(find.textContaining('Bradford Opticians'), findsNothing);
    await tester.tap(find.text('Show all'));
    await tester.pumpAndSettle();
    expect(find.text('Showing 9 of 9'), findsOneWidget);
    expect(find.text('Show all'), findsNothing);
    for (final name in ['Bradford Opticians', 'Wakefield Florists', 'Hull Estate Agents']) {
      expect(find.textContaining(name), findsOneWidget);
    }
  });

  testWidgets('tapping a row opens that pool on the right', (tester) async {
    final app = await _pumpPools(tester, location: Routes.pools);
    await tester.tap(find.textContaining('Harrogate Vets'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.pool('pool-1'));
    expect(find.text('Pool 1 · Harrogate Vets · 5 of 5 · £30 each'), findsOneWidget);
    expect(find.text('Ripon Road Vets'), findsNothing); // inside a rich text
    expect(find.textContaining('Ripon Road Vets'), findsOneWidget);
    expect(find.text('No questions yet.'), findsOneWidget);
  });

  testWidgets('a reply with card or bank details is not sent', (tester) async {
    await _pumpPools(tester, location: Routes.pools);
    await tester.enterText(find.byType(TextField), 'Pay by card 4242 4242 4242 4242 and we start today.');
    await tester.tap(find.text('Reply to the pool'));
    await tester.pumpAndSettle();
    expect(find.text(_blockedMessage), findsOneWidget);
    expect(find.text('Pin'), findsNothing);
    expect(find.text('Question waiting'), findsOneWidget);
    await expectScreen(tester, 'pools_payment_blocked');

    await tester.enterText(find.byType(TextField), 'Thanks');
    await tester.pump();
    expect(find.text(_blockedMessage), findsNothing);
  });

  test('card and bank number patterns', () {
    expect(hasPaymentDetails('4242 4242 4242 4242'), isTrue);
    expect(hasPaymentDetails('card 4242-4242-4242-4242'), isTrue);
    expect(hasPaymentDetails('378282246310005'), isTrue);
    expect(hasPaymentDetails('sort code 12-34-56 account 12345678'), isTrue);
    expect(hasPaymentDetails('12345678, 12 34 56'), isTrue);
    expect(hasPaymentDetails('Call 0113 496 0000 before 11 Dec'), isFalse);
    expect(hasPaymentDetails('We can do it by 11 Dec 2026 for £34'), isFalse);
  });

  testWidgets('a sent reply shows in the thread with Pin, only on the vendor reply', (tester) async {
    final app = await _pumpPools(tester, location: Routes.pools);
    await tester.tap(find.text('Reply to the pool'));
    await tester.pumpAndSettle();
    expect(find.text(_draft), findsOneWidget); // now in the thread, box empty
    expect(app.api.calls.where((c) => c.$2 == 'vendor_post_comment').single.$3, {
      'p_pool_id': 'pool-7',
      'p_body': _draft,
      'p_parent_id': 'c-7-1', // answers Glow Studio's question
    });
    expect(find.text('Pin'), findsOneWidget);
    expect(find.text('Need a reply 0'), findsOneWidget);
    expect(find.text('Question waiting'), findsNothing);
    await expectScreen(tester, 'pools_sent');

    await tester.tap(find.text('Pin'));
    await tester.pumpAndSettle();
    expect(find.text('Unpin'), findsOneWidget);
    await tester.tap(find.text('Unpin'));
    await tester.pumpAndSettle();
    expect(find.text('Pin'), findsOneWidget);
    expect(
      [for (final c in app.api.calls.where((c) => c.$2 == 'pin_comment')) c.$3],
      [
        {'p_comment_id': 'c-7-v1', 'p_pinned': true},
        {'p_comment_id': 'c-7-v1', 'p_pinned': false},
      ],
    );
  });

  testWidgets('phone: the list fits without overflow', (tester) async {
    await _pumpPools(tester, location: Routes.pools, size: phone);
    expect(tester.takeException(), isNull);
    expect(find.text('Payflow Payroll: 9 pools, 38 businesses'), findsOneWidget);
  });

  group('wired to the backend', () {
    void asRole(FakePoolrApi api, String role) => api.onRpc(
      'my_vendors',
      (_) => [
        {
          'vendor_id': sampleVendorId,
          'business_name': 'Payflow Ltd',
          'trading_name': 'Payflow',
          'country_code': 'GB',
          'currency': 'GBP',
          'status': 'approved',
          'role': role,
        },
      ],
    );

    test('vendor_pools maps into the table rows', () {
      final payload = VendorPoolsPayload.fromJson({
        'products': [
          {'product_id': 'p1', 'name': 'Payflow Payroll', 'status': 'live', 'pools': 3, 'businesses': 9},
        ],
        'pools': [
          {
            'pool_id': 'a',
            'product_id': 'p1',
            'number': 2,
            'label': 'Pool 2',
            'status': 'live',
            'seats_now': 5,
            'max_seats': 5,
            'price_now_minor': 3000,
            'currency': 'GBP',
            'started_at': '2025-11-03T12:00:00Z',
            'needs_reply': false,
            'renews_at': '2027-01-20T12:00:00Z',
            'next_tier': null,
            'seat_opening_at': '2027-01-04T12:00:00Z',
          },
          {
            'pool_id': 'b',
            'product_id': 'p1',
            'number': 3,
            'label': 'Pool 3 · Leeds',
            'status': 'forming',
            'seats_now': 2,
            'max_seats': 5,
            'seats_to_start': 1,
            'price_now_minor': 3800,
            'currency': 'GBP',
            'started_at': null,
            'needs_reply': false,
            'renews_at': null,
            'next_tier': {'seats': 3, 'price_minor': 3800},
          },
          {
            'pool_id': 'c',
            'product_id': 'p1',
            'number': 4,
            'label': 'Pool 4 · York',
            'status': 'live',
            'seats_now': 4,
            'max_seats': 5,
            'price_now_minor': 3400,
            'currency': 'GBP',
            'started_at': '2026-09-08T12:00:00Z',
            'needs_reply': true,
            'renews_at': '2026-12-10T12:00:00Z',
            'next_tier': {'seats': 5, 'price_minor': 3000},
          },
        ],
      });
      final data = poolsDataFrom(payload, boardTime);
      // The pool with a question waiting comes first and opens by default.
      expect(data.pools.map((p) => p.id), ['c', 'a', 'b']);
      expect(data.defaultPoolId, 'c');
      expect(data.products.single.businessCount, 9);
      expect(data.products.single.seatNote, 'Pool 2 has a seat opening on 4 Jan.');

      final [c, a, b] = data.pools;
      expect(c.status, PoolStatusKind.questionWaiting);
      expect(c.name, 'York');
      expect(c.priceDropNote, '1 more and everyone drops to £30');
      expect(a.status, PoolStatusKind.allGood); // renews in 46 days
      expect(a.name, 'Payflow Payroll'); // no town in the label
      expect(a.started, 'Nov 2025');
      expect(a.priceDropNote, isNull);
      expect(b.status, PoolStatusKind.forming);
      expect(b.currentPriceMinor, isNull); // a dash until it starts
      expect(b.started, 'Forming');
      expect(b.seatsToStart, 1);
      expect(b.priceDropNote, isNull);
    });

    test('pool_members and pool_comments map into the open pool', () {
      final members = [
        for (final j in [
          {
            'seat_id': 's1',
            'business_name': 'Cut & Co',
            'status': 'active',
            'joined_at': '2026-09-01T12:00:00Z',
            'started_at': '2026-09-08T12:00:00Z',
            'setup_due_at': '2026-09-17T12:00:00Z',
            'setup_confirmed_at': '2026-09-10T12:00:00Z',
            'received_at': null,
          },
          {
            'seat_id': 's2',
            'business_name': 'Paws & Claws',
            'status': 'notice',
            'joined_at': '2025-12-01T12:00:00Z',
            'started_at': '2025-12-19T12:00:00Z',
            'setup_due_at': '2025-12-30T12:00:00Z',
            'setup_confirmed_at': null,
            'received_at': '2025-12-22T12:00:00Z',
          },
          {
            'seat_id': 's3',
            'business_name': 'Glow Studio',
            'status': 'active',
            'joined_at': '2026-12-02T12:00:00Z',
            'started_at': '2026-12-02T12:00:00Z',
            'setup_due_at': '2026-12-11T12:00:00Z',
            'setup_confirmed_at': null,
            'received_at': null,
          },
          {'seat_id': 's4', 'business_name': 'Smile Leeds', 'status': 'pledged', 'joined_at': '2026-12-01T12:00:00Z'},
        ])
          PoolMemberRow.fromJson(j),
      ];
      final comments = PoolCommentsPayload.fromJson({
        'vendor_reply_hours': 2.5,
        'comments': [
          // Newest first, as the backend sends them.
          {
            'id': 'n',
            'body': 'Prices are protected this month.',
            'created_at': '2026-12-05T18:00:00Z',
            'pinned': true,
            'is_vendor': false,
            'is_poolr': true,
            'author_first_name': 'Poolr',
            'author_business_name': null,
          },
          {
            'id': 'v',
            'body': 'Happy to help.',
            'created_at': '2026-12-05T17:00:00Z',
            'is_vendor': true,
            'author_business_name': 'Payflow',
          },
          {
            'id': 'q',
            'body': 'Can we import from Sage?',
            'created_at': '2026-12-05T10:00:00Z',
            'is_question': true,
            'answered_at': null,
            'author_first_name': 'Jade',
            'author_business_name': 'Glow Studio',
          },
        ],
      });
      final pool = PoolRow.fromJson({
        'pool_id': 'x',
        'product_id': 'p',
        'status': 'live',
        'seat_opening_at': '2027-01-04T12:00:00Z',
      });
      final detail = poolDetailFrom(members, comments, pool, boardTime);

      expect(
        [for (final m in detail.members) '${m.businessName} · ${m.note}'],
        [
          'Glow Studio · joined 2 Dec · setup due 11 Dec', // waiting on the vendor, so first
          'Cut & Co · since Sep',
          'Paws & Claws · since Dec 2025 · leaving 4 Jan',
          'Smile Leeds · joined 1 Dec',
        ],
      );
      expect([for (final m in detail.members) m.setupWaiting], [true, false, false, false]);
      expect([for (final m in detail.members) m.removable], [true, true, true, false]);

      expect(detail.comments.map((c) => c.id), ['q', 'v', 'n']); // oldest first
      expect(detail.openQuestionId, 'q');
      final [q, v, n] = detail.comments;
      expect((q.authorName, q.age, q.isQuestion, q.canPin), ('Glow Studio', '9 hrs ago', true, false));
      expect((v.authorName, v.canPin), ('Payflow', true));
      // Poolr notices are never the vendor's to pin or unpin.
      expect((n.authorName, n.pinned, n.canPin), ('Poolr', true, false));
    });

    testWidgets('a failed load shows the plain error card', (tester) async {
      await _pumpPools(tester, location: Routes.pools, setUp: (api, _) => api.failRpc('vendor_pools', 'NOT_ALLOWED'));
      expect(find.text("We couldn't load this page"), findsOneWidget);
    });

    testWidgets('the open pool failing to load keeps the list', (tester) async {
      await _pumpPools(tester, location: Routes.pools, setUp: (api, _) => api.failRpc('pool_comments', 'NOT_FOUND'));
      expect(find.text('Payflow Payroll: 9 pools, 38 businesses'), findsOneWidget);
      expect(find.text('Pool 7 · Leeds Salons · 4 of 5 · £34 each'), findsOneWidget);
      expect(find.text("We couldn't load this page"), findsOneWidget);
      await expectScreen(tester, 'pools_wire_detail_failed');
    });

    testWidgets('no pools yet', (tester) async {
      await _pumpPools(
        tester,
        location: Routes.pools,
        setUp: (api, _) => api.onRpc('vendor_pools', (_) => {'products': <Object>[], 'pools': <Object>[]}),
      );
      expect(find.text('No pools yet'), findsOneWidget);
      await expectScreen(tester, 'pools_wire_empty');
    });

    testWidgets('the server refusing card or bank details shows the safety sentence', (tester) async {
      await _pumpPools(
        tester,
        location: Routes.pools,
        setUp: (api, _) => api.failRpc(
          'vendor_post_comment',
          'COMMENT_HAS_PAYMENT_DETAILS',
          hint: "Please don't share card or bank details in comments.",
        ),
      );
      await tester.enterText(find.byType(TextField), 'Pay into account ending one two three.');
      await tester.tap(find.text('Reply to the pool'));
      await tester.pumpAndSettle();
      expect(find.text(_blockedMessage), findsOneWidget);
      expect(find.text('Question waiting'), findsOneWidget);
    });

    testWidgets('another refusal shows the hint, or a plain sentence', (tester) async {
      final app = await _pumpPools(
        tester,
        location: Routes.pools,
        setUp: (api, _) => api.failRpc('vendor_post_comment', 'RATE_LIMITED'),
      );
      await tester.tap(find.text('Reply to the pool'));
      await tester.pumpAndSettle();
      expect(find.text('Too many tries for now. Please wait a little and try again.'), findsOneWidget);
      expect(find.text(_draft), findsOneWidget); // still in the box
      await expectScreen(tester, 'pools_wire_reply_refused');

      app.api.failRpc('vendor_post_comment', 'INVALID_INPUT', hint: 'Comments are 1 to 2,000 characters.');
      await tester.tap(find.text('Reply to the pool'));
      await tester.pumpAndSettle();
      expect(find.text('Comments are 1 to 2,000 characters.'), findsOneWidget);
    });

    testWidgets('Pin is offered only on the vendor\'s own comments, never on Poolr notices', (tester) async {
      await _pumpPools(
        tester,
        location: Routes.pools,
        setUp: (api, _) => api.onRpc(
          'pool_comments',
          (_) => {
            'vendor_reply_hours': null,
            'comments': [
              {
                'id': 'n',
                'body': 'Poolr notice',
                'created_at': '2026-12-05T18:00:00Z',
                'pinned': true,
                'is_vendor': false,
                'is_poolr': true,
                'author_first_name': 'Poolr',
              },
              {
                'id': 'v',
                'body': 'Our reply',
                'created_at': '2026-12-05T17:00:00Z',
                'is_vendor': true,
                'author_business_name': 'Payflow',
              },
              {
                'id': 'q',
                'body': 'A question',
                'created_at': '2026-12-05T10:00:00Z',
                'is_question': true,
                'author_business_name': 'Glow Studio',
              },
            ],
          },
        ),
      );
      expect(find.text('Poolr notice'), findsOneWidget);
      expect(find.text('Pin'), findsOneWidget); // on "Our reply" only
      expect(find.text('Unpin'), findsNothing); // the pinned Poolr notice has none
    });

    testWidgets('Confirm set-up calls confirm_setup and the note updates', (tester) async {
      final app = await _pumpPools(tester, location: Routes.pools);
      expect(find.textContaining('setup due 11 Dec', findRichText: true), findsOneWidget);
      await tester.tap(find.text('Confirm set-up'));
      await tester.pumpAndSettle();
      expect(app.api.calls.where((c) => c.$2 == 'confirm_setup').single.$3, {'p_seat_id': 's-7-1'});
      expect(find.text('Confirm set-up'), findsNothing);
      expect(find.textContaining('setup due', findRichText: true), findsNothing);
      expect(find.textContaining('Glow Studio · since Dec', findRichText: true), findsOneWidget);
    });

    testWidgets('a refused set-up confirmation says so', (tester) async {
      await _pumpPools(tester, location: Routes.pools, setUp: (api, _) => api.failRpc('confirm_setup', 'NOT_FOUND'));
      await tester.tap(find.text('Confirm set-up'));
      await tester.pumpAndSettle();
      expect(find.text("We couldn't confirm the set-up. Please try again."), findsOneWidget);
    });

    testWidgets('Ask to remove a member sends the seat and reason to Poolr', (tester) async {
      final app = await _pumpPools(tester, location: Routes.pools);
      await tester.tap(find.text('Ask to remove a member'));
      await tester.pumpAndSettle();
      expect(find.text('Send to Poolr'), findsOneWidget);
      await tester.tap(find.text('Cut & Co'));
      await tester.pump();
      await expectScreen(tester, 'pools_wire_remove_member');

      const reason = 'They have not paid their setup invoice and stopped answering.';
      await tester.enterText(find.byType(TextField).last, reason);
      await tester.pump();
      await tester.tap(find.text('Send to Poolr'));
      await tester.pumpAndSettle();
      expect(app.api.calls.where((c) => c.$2 == 'request_member_removal').single.$3, {
        'p_seat_id': 's-7-2',
        'p_reason': reason,
      });
      expect(find.text('Sent to Poolr'), findsOneWidget);
      await expectScreen(tester, 'pools_wire_remove_sent');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Sent to Poolr'), findsNothing);
    });

    testWidgets('a refused removal shows the hint', (tester) async {
      await _pumpPools(
        tester,
        location: Routes.pools,
        setUp: (api, _) =>
            api.failRpc('request_member_removal', 'WRONG_STATE', hint: 'A removal request is already open.'),
      );
      await tester.tap(find.text('Ask to remove a member'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hair by Nia'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).last, 'Abusive messages to our staff.');
      await tester.pump();
      await tester.tap(find.text('Send to Poolr'));
      await tester.pumpAndSettle();
      expect(find.text('A removal request is already open.'), findsOneWidget);
    });

    testWidgets('support can confirm set-ups but not ask to remove members', (tester) async {
      await _pumpPools(tester, location: Routes.pools, setUp: (api, _) => asRole(api, 'support'));
      expect(find.text('Ask to remove a member'), findsNothing);
      expect(find.text('Confirm set-up'), findsOneWidget);
      await expectScreen(tester, 'pools_wire_support');
    });

    testWidgets('finance sees members without set-up or removal actions', (tester) async {
      await _pumpPools(tester, location: Routes.pools, setUp: (api, _) => asRole(api, 'finance'));
      expect(find.text('Ask to remove a member'), findsNothing);
      expect(find.text('Confirm set-up'), findsNothing);
      expect(find.textContaining('setup due 11 Dec', findRichText: true), findsOneWidget);
    });

    testWidgets('replying keeps the list order and the open pool', (tester) async {
      final app = await _pumpPools(tester, location: Routes.pools);
      await tester.tap(find.text('Reply to the pool'));
      await tester.pumpAndSettle();
      // Pool 7 no longer waits, but it stays first and open.
      expect(find.text('Pool 7 · Leeds Salons · 4 of 5 · £34 each'), findsOneWidget);
      expect(app.router.state.uri.path, Routes.pools);
      final pool7 = tester.getTopLeft(find.text('Pool 7 · Leeds Salons', findRichText: true)).dy;
      final pool1 = tester.getTopLeft(find.text('Pool 1 · Harrogate Vets', findRichText: true)).dy;
      expect(pool7, lessThan(pool1));
    });
  });
}
