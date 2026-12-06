import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/data/admin_api.dart';
import 'package:poolr_admin/src/data/fake_admin_api.dart';
import 'package:poolr_admin/src/features/resources/resources_data.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

Future<TestAdmin> _open(WidgetTester tester, {Size size = const Size(1440, 1180), FakeAdminApi? api}) => pumpAdminApp(
  tester,
  location: Routes.resources,
  size: size,
  overrides: [if (api != null) adminApiProvider.overrideWithValue(api)],
);

/// The calls to [fn], in order.
List<Map<String, Object?>> _calls(FakeAdminApi api, String fn) => [
  for (final (name, params) in api.calls)
    if (name == fn) params,
];

/// Opens the reason box on [reject], types a reason and confirms.
Future<void> _reject(WidgetTester tester, Finder reject, {String reason = 'Not a fit for the feed.'}) async {
  await tester.tap(reject);
  await tester.pumpAndSettle();
  expect(find.text('Reject this post?'), findsOneWidget);
  await tester.enterText(find.byType(TextField), reason);
  await tester.pumpAndSettle();
  await tester.tap(find.bySemanticsLabel('Reject').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('A6 shows both posts, the figures and the feed rules', (tester) async {
    await _open(tester);
    expect(find.text('Posts to check'), findsOneWidget);
    expect(find.text('Sponsored'), findsOneWidget);
    expect(find.text(' · Ledgerly · £350 for 2 weeks · UK'), findsOneWidget);
    expect(find.text('Submitted 2 Dec'), findsOneWidget);
    expect(find.text('Free GDPR template pack for small firms'), findsOneWidget);
    expect(find.textContaining('Claude: claims "checked by a solicitor"'), findsOneWidget);
    expect(find.text('Guide'), findsOneWidget);
    expect(find.text(' · Member: Cut & Co · UK'), findsOneWidget);
    expect(find.text('How we cut our card fees by a third'), findsOneWidget);
    expect(find.text('Ask a question'), findsOneWidget);
    expect(find.text('£4,200'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text('Paying never changes a grade.'), findsOneWidget);
  });

  group('repository', () {
    test('maps the review queue rows to posts', () async {
      final posts = await ResourcesRepository(FakeAdminApi()).reviewQueue();
      expect(posts, hasLength(2));
      final gdpr = posts.first;
      expect(gdpr.id, 'post_gdpr_pack');
      expect(gdpr.kind, ResourceKind.sponsored);
      expect(gdpr.authorName, 'Ledgerly');
      expect(gdpr.vendorName, 'Ledgerly');
      expect(gdpr.from, 'Ledgerly');
      expect(gdpr.country, 'UK');
      expect(gdpr.submitted, 'Submitted 2 Dec');
      expect(gdpr.aiCheck!.suggestion, 'question');
      expect(gdpr.aiCheckText, startsWith('Claude: claims "checked by a solicitor"'));
      expect(gdpr.sponsorPriceMinor, 35000);
      expect(gdpr.sponsorWeeks, 2);
      final guide = posts.last;
      expect(guide.kind, ResourceKind.guide);
      expect(guide.vendorName, isNull);
      expect(guide.from, 'Member: Cut & Co');
      expect(guide.submitted, isNull);
      expect(guide.aiCheckText, isNull);
    });

    test('asks for pending posts and passes the country to the stats', () async {
      final api = FakeAdminApi();
      final repo = ResourcesRepository(api);
      await repo.reviewQueue();
      final stats = await repo.stats(countryCode: 'GB');
      expect(api.calls.first.$1, 'resource_review_queue');
      expect(api.calls.first.$2, {'p_status': 'pending'});
      expect(api.calls.last.$1, 'resources_stats');
      expect(api.calls.last.$2, {'p_country_code': 'GB'});
      expect(stats.postsPublished, 86);
      expect(stats.waiting, 2);
      expect(stats.sponsoredRevenueMinor, 420000);
    });

    test('maps a null sponsored revenue, as the contract returns it today', () {
      final stats = ResourcesStats.fromJson({'posts_published': 3, 'waiting': 1, 'sponsored_revenue_minor': null});
      expect(stats.sponsoredRevenueMinor, isNull);
      expect(stats.postsPublished, 3);
    });
  });

  testWidgets('loading shows a quiet line, then the posts', (tester) async {
    final queue = Completer<Object?>();
    final api = FakeAdminApi(extra: {'resource_review_queue': (_) => queue.future});
    final app = await _open(tester, api: api);
    expect(find.text('Loading posts…'), findsOneWidget);
    queue.complete([
      {
        'id': 'p1',
        'kind': 'freebie',
        'title': 'A free thing',
        'body': 'Free.',
        'author_name': 'Acme',
        'vendor_id': 'v1',
        'country_code': 'UK',
        'status': 'pending',
        'ai_check': null,
      },
    ]);
    await app.tester.pumpAndSettle();
    expect(find.text('Loading posts…'), findsNothing);
    expect(find.text('A free thing'), findsOneWidget);
    expect(find.text('Freebie'), findsOneWidget);
  });

  testWidgets('a failed load says so, and Try again loads it', (tester) async {
    var fail = true;
    final api = FakeAdminApi(
      extra: {
        'resources_stats': (_) {
          if (fail) throw const AdminApiException('NOT_ALLOWED');
          return {'posts_published': 86, 'waiting': 2, 'sponsored_revenue_minor': null};
        },
      },
    );
    await _open(tester, api: api);
    expect(find.text("Couldn't load the posts."), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load the posts."), findsNothing);
    expect(find.text('Free GDPR template pack for small firms'), findsOneWidget);
  });

  testWidgets('a null sponsored revenue shows a dash', (tester) async {
    final api = FakeAdminApi(
      extra: {
        'resources_stats': (_) => {'posts_published': 86, 'waiting': 2, 'sponsored_revenue_minor': null},
      },
    );
    await _open(tester, api: api);
    expect(find.text('–'), findsOneWidget);
    expect(find.text('£4,200'), findsNothing);
  });

  testWidgets('Publish calls review_resource_post, then refreshes the queue and figures', (tester) async {
    final api = FakeAdminApi();
    await _open(tester, api: api);
    expect(_calls(api, 'resource_review_queue'), hasLength(1));
    expect(_calls(api, 'resources_stats'), hasLength(1));

    await tester.tap(find.bySemanticsLabel('Publish').first);
    await tester.pumpAndSettle();
    expect(_calls(api, 'review_resource_post'), [
      {'p_post_id': 'post_gdpr_pack', 'p_action': 'publish', 'p_note': null},
    ]);
    expect(_calls(api, 'resource_review_queue'), hasLength(2));
    expect(_calls(api, 'resources_stats'), hasLength(2));
    expect(find.text('Published'), findsOneWidget);
    expect(find.text('Free GDPR template pack for small firms'), findsNothing);
    expect(find.text('How we cut our card fees by a third'), findsOneWidget);
    expect(find.text('87'), findsOneWidget);
  });

  testWidgets('Reject asks for a reason, sends it, and an empty list says so', (tester) async {
    final api = FakeAdminApi();
    await _open(tester, api: api);
    await _reject(tester, find.bySemanticsLabel('Reject').last);
    expect(_calls(api, 'review_resource_post').single, {
      'p_post_id': 'post_card_fees',
      'p_action': 'reject',
      'p_note': 'Not a fit for the feed.',
    });
    expect(find.text('Reject this post?'), findsNothing);
    expect(find.text('Rejected'), findsOneWidget);
    expect(find.text('How we cut our card fees by a third'), findsNothing);
    expect(find.text('Nothing to check.'), findsNothing);

    await _reject(tester, find.bySemanticsLabel('Reject'));
    expect(find.text('Free GDPR template pack for small firms'), findsNothing);
    expect(find.text('Nothing to check.'), findsOneWidget);
  });

  testWidgets('Reject does nothing until a reason is typed, Cancel keeps the post', (tester) async {
    final api = FakeAdminApi();
    await _open(tester, api: api);
    await tester.tap(find.bySemanticsLabel('Reject').last);
    await tester.pumpAndSettle();
    expect(find.text('Reason for rejecting'), findsWidgets);
    await tester.tap(find.bySemanticsLabel('Reject').last, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Reject this post?'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Reject this post?'), findsNothing);
    expect(_calls(api, 'review_resource_post'), isEmpty);
    expect(find.text('How we cut our card fees by a third'), findsOneWidget);
  });

  testWidgets('Ask a question sends the question as the note', (tester) async {
    final api = FakeAdminApi();
    await _open(tester, api: api);
    await tester.tap(find.bySemanticsLabel('Ask a question'));
    await tester.pumpAndSettle();
    expect(find.text('Ask Ledgerly a question'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Which firm checked the templates?');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(_calls(api, 'review_resource_post').single, {
      'p_post_id': 'post_gdpr_pack',
      'p_action': 'question',
      'p_note': 'Which firm checked the templates?',
    });
    expect(find.text('Ask Ledgerly a question'), findsNothing);
    expect(find.text('Question sent to Ledgerly'), findsOneWidget);
    // Now waiting on the vendor (status question), so off the pending queue.
    expect(_calls(api, 'resource_review_queue'), hasLength(2));
    expect(find.text('Free GDPR template pack for small firms'), findsNothing);
  });

  testWidgets('RATE_LIMITED reads plainly and keeps the post', (tester) async {
    final api = FakeAdminApi(extra: {'review_resource_post': (_) => throw const AdminApiException('RATE_LIMITED')});
    await _open(tester, api: api);
    await tester.tap(find.bySemanticsLabel('Publish').first);
    await tester.pumpAndSettle();
    expect(find.text("You've reached the limit of 20 money decisions an hour. Try again later."), findsOneWidget);
    expect(find.text('Published'), findsNothing);
    expect(find.text('Free GDPR template pack for small firms'), findsOneWidget);
  });

  testWidgets('Send does nothing until a question is typed, Cancel closes', (tester) async {
    await _open(tester);
    await tester.tap(find.bySemanticsLabel('Ask a question'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Ask Ledgerly a question'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Ask Ledgerly a question'), findsNothing);
    expect(find.text('Question sent to Ledgerly'), findsNothing);
  });

  testWidgets('post text is plain text, never a link', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester);
    final node = tester.getSemantics(
      find.text('Five ready-to-use templates, checked by a solicitor. Download free, no sign-up needed.'),
    );
    expect(node.flagsCollection.isLink, isFalse);
    handle.dispose();
  });

  testWidgets('country filter US hides the UK posts and asks for US figures', (tester) async {
    final api = FakeAdminApi();
    await _open(tester, api: api);
    await tester.tap(find.byTooltip('Choose a country'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('US').last);
    await tester.pumpAndSettle();
    expect(find.text('Free GDPR template pack for small firms'), findsNothing);
    expect(find.text('Nothing to check.'), findsOneWidget);
    expect(_calls(api, 'resources_stats').last, {'p_country_code': 'US'});
  });

  testWidgets('narrow window stacks the columns', (tester) async {
    await _open(tester, size: const Size(700, 1400));
    expect(find.text('Feed rules'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A6 meets tap target guidelines, with the dialogs open too', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.tap(find.bySemanticsLabel('Ask a question'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.tap(find.bySemanticsLabel('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Reject').last);
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
