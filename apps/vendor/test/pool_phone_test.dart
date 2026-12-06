import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_vendor/src/data/backend.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/pool_phone/pool_phone_data.dart';
import 'package:poolr_vendor/src/features/pools/pools_repository.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

const _blockedMessage = "For your safety, comments can't include card or bank details.";

/// Board M3's reply, typed in by the tests: real data starts with an empty box.
const draftReply = "Yes. Send us your Sage export and we'll do the import before 11 Dec. No charge.";

/// Board M3's "Saved reply: setup times" chip (the board does not show its text).
const setupTimesReply = SavedReply(
  label: 'setup times',
  body: 'Setup takes 2 working days once we have your details. We do the first run with you.',
);

/// Board M3: the phone with the saved reply chip and the draft typed in.
Future<VendorTestApp> _pumpBoard(
  WidgetTester tester, {
  Size size = phone,
  void Function(FakePoolrApi api, FakeAuthRepository auth)? setUp,
}) async {
  final app = await pumpVendorApp(
    tester,
    location: Routes.pool('pool-7'),
    size: size,
    setUp: setUp,
    overrides: [
      savedRepliesProvider.overrideWithValue(const [setupTimesReply]),
    ],
  );
  await tester.enterText(find.byType(TextField), draftReply);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  return app;
}

void main() {
  final location = Routes.pool('pool-7');

  testWidgets('phone: shows the pool, the question and the drafted reply', (tester) async {
    await _pumpBoard(tester);
    expect(find.text('Pool 7 · Leeds Salons'), findsOneWidget);
    expect(find.text('Payflow Payroll · 4 of 5 · £34'), findsOneWidget);
    expect(find.textContaining('Glow Studio', findRichText: true), findsOneWidget);
    expect(find.textContaining('9 hrs ago', findRichText: true), findsOneWidget);
    expect(find.text('Can we import our old payroll from Sage before the first run?'), findsOneWidget);
    expect(find.text('Everyone in the pool sees your reply.'), findsOneWidget);
    expect(find.text(draftReply), findsOneWidget);
    expect(find.text('Saved reply: setup times'), findsOneWidget);
    expect(find.text('Dictate'), findsOneWidget);
    expect(find.text('Send reply'), findsOneWidget);
    expect(find.text('Pin'), findsNothing);
    await expectScreen(tester, 'pool_phone');
  });

  testWidgets('real data: the box starts empty, Send is off, no saved replies', (tester) async {
    final app = await pumpVendorApp(tester, location: location, size: phone);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    expect(find.textContaining('Saved reply'), findsNothing);
    expect(find.text(draftReply), findsNothing);
    await expectScreen(tester, 'pool_phone_wire_reply_empty');
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(app.api.calls.where((c) => c.$2 == 'vendor_post_comment'), isEmpty);

    await tester.enterText(find.byType(TextField), 'Happy to help.');
    await tester.pump();
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(app.api.calls.where((c) => c.$2 == 'vendor_post_comment').single.$3['p_body'], 'Happy to help.');
  });

  test('signing out drops every pool family provider', () async {
    final backend = sampleBackend();
    final container = ProviderContainer(
      overrides: [
        poolrApiProvider.overrideWithValue(backend.api),
        authRepositoryProvider.overrideWithValue(backend.auth),
      ],
    );
    addTearDown(container.dispose);
    final subs = [
      container.listen(poolMembersProvider('pool-7'), (_, _) {}),
      container.listen(poolCommentsProvider('pool-7'), (_, _) {}),
    ];
    addTearDown(() {
      for (final s in subs) {
        s.close();
      }
    });
    await container.read(poolMembersProvider('pool-7').future);
    await container.read(poolCommentsProvider('pool-7').future);
    int count(String rpc) => backend.api.calls.where((c) => c.$2 == rpc).length;
    expect((count('pool_members'), count('pool_comments')), (1, 1));

    await backend.auth.signOut();
    await Future<void>.delayed(Duration.zero);
    await container.read(poolMembersProvider('pool-7').future);
    await container.read(poolCommentsProvider('pool-7').future);
    expect((count('pool_members'), count('pool_comments')), (2, 2));
  });

  testWidgets('back goes to Pools', (tester) async {
    final app = await pumpVendorApp(tester, location: location, size: phone);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.pools);
  });

  testWidgets('saved reply drops its text into the box', (tester) async {
    await _pumpBoard(tester);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    await tester.tap(find.text('Saved reply: setup times'));
    await tester.pump();
    expect(find.text(setupTimesReply.body), findsOneWidget);
  });

  testWidgets('sending posts the reply in the thread with Pin, and Pin toggles', (tester) async {
    final app = await _pumpBoard(tester);
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(app.api.calls.where((c) => c.$2 == 'vendor_post_comment').single.$3, {
      'p_pool_id': 'pool-7',
      'p_body': draftReply,
      'p_parent_id': 'c-7-1',
    });
    expect(find.text(draftReply), findsOneWidget); // now in the thread
    expect(find.textContaining('just now', findRichText: true), findsOneWidget);
    expect(find.text('Pin'), findsOneWidget); // only on the vendor's own reply
    await expectScreen(tester, 'pool_phone_sent');

    await tester.tap(find.text('Pin'));
    await tester.pumpAndSettle();
    expect(find.text('Unpin'), findsOneWidget);
    expect(find.textContaining('Pinned', findRichText: true), findsOneWidget);
    expect(app.api.calls.where((c) => c.$2 == 'pin_comment').single.$3, {'p_comment_id': 'c-7-v1', 'p_pinned': true});
  });

  testWidgets('card or bank details are not sent', (tester) async {
    await _pumpBoard(tester);
    await tester.enterText(find.byType(TextField), 'Pay us on 4242 4242 4242 4242 and we start today.');
    await tester.pump();
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(find.text(_blockedMessage), findsOneWidget);
    expect(find.text('Pin'), findsNothing);
    await expectScreen(tester, 'pool_phone_payment_blocked');

    await tester.enterText(find.byType(TextField), 'Happy to help.');
    await tester.pump();
    expect(find.text(_blockedMessage), findsNothing);
  });

  test('payment detail check', () {
    expect(hasPaymentDetails('4242 4242 4242 4242'), isTrue);
    expect(hasPaymentDetails('4242-4242-4242-4242'), isTrue);
    expect(hasPaymentDetails('card 4000056655665556123'), isTrue); // 19 digits
    expect(hasPaymentDetails('Sort code 12-34-56, account 12345678'), isTrue);
    expect(hasPaymentDetails('123456 12345678'), isTrue);
    expect(hasPaymentDetails(draftReply), isFalse);
    expect(hasPaymentDetails('Call 0113 496 0000'), isFalse); // 11 digits
    expect(hasPaymentDetails('Order 12345678 is on its way'), isFalse);
    expect(hasPaymentDetails('Setup by 11 Dec, 2 working days'), isFalse);
  });

  testWidgets('computer: the same address shows no overflow', (tester) async {
    await pumpVendorApp(tester, location: location, size: desktop);
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow phone: no overflow after sending a reply', (tester) async {
    await _pumpBoard(tester, size: const Size(320, 640));
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed load shows the plain error card', (tester) async {
    await pumpVendorApp(
      tester,
      location: location,
      size: phone,
      setUp: (api, _) => api.failRpc('pool_comments', 'NOT_FOUND'),
    );
    expect(find.text("We couldn't load this page"), findsOneWidget);
  });

  testWidgets('the server refusing card or bank details shows the safety sentence', (tester) async {
    await pumpVendorApp(
      tester,
      location: location,
      size: phone,
      setUp: (api, _) => api.failRpc(
        'vendor_post_comment',
        'COMMENT_HAS_PAYMENT_DETAILS',
        hint: "Please don't share card or bank details in comments.",
      ),
    );
    await tester.enterText(find.byType(TextField), 'Our bank is on the invoice, account ending in four.');
    await tester.pump();
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(find.text(_blockedMessage), findsOneWidget);
    expect(find.text('Pin'), findsNothing);
  });

  testWidgets('another refusal shows the hint, or a plain sentence', (tester) async {
    await _pumpBoard(tester, setUp: (api, _) => api.failRpc('vendor_post_comment', 'NOT_ALLOWED'));
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(find.text('Only the owner and support team can reply in pools.'), findsOneWidget);
    expect(find.text(draftReply), findsOneWidget); // still in the box
    await expectScreen(tester, 'pool_phone_wire_reply_refused');
  });

  test('vendor_pools and pool_comments map into the phone thread', () {
    final pools = VendorPoolsPayload.fromJson({
      'products': [
        {'product_id': 'p', 'name': 'Payflow Payroll', 'businesses': 4},
      ],
      'pools': [
        {
          'pool_id': 'x',
          'product_id': 'p',
          'number': 7,
          'label': 'Pool 7 · Leeds',
          'status': 'live',
          'seats_now': 4,
          'max_seats': 5,
          'price_now_minor': 3400,
          'currency': 'GBP',
        },
      ],
    });
    final comments = PoolCommentsPayload.fromJson({
      'vendor_reply_hours': null,
      'comments': [
        {
          'id': 'n',
          'body': 'Poolr notice',
          'created_at': '2026-12-05T18:00:00Z',
          'pinned': true,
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
          'author_first_name': 'Jade',
          'author_business_name': 'Glow Studio',
        },
      ],
    });
    final pool = pools.pool('x')!;
    final thread = poolThreadFrom(pool, pools.product('p'), comments);
    expect((thread.number, thread.name, thread.productName), (7, 'Leeds', 'Payflow Payroll'));
    expect((thread.seatsNow, thread.seatsTarget, thread.priceMinor), (4, 5, 3400));
    expect(thread.openQuestionId, 'q');
    expect(
      [for (final c in thread.comments) (c.id, c.author, c.authorName, c.canPin)],
      [
        ('q', CommentAuthor.member, 'Glow Studio', false),
        ('v', CommentAuthor.vendor, 'Payflow', true),
        ('n', CommentAuthor.poolr, 'Poolr', false),
      ],
    );
  });
}
