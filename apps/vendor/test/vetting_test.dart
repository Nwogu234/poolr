import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/vetting/vetting_data.dart';
import 'package:poolr_vendor/src/features/vetting/vetting_fixtures.dart';
import 'package:poolr_vendor/src/features/vetting/vetting_repository.dart';
import 'package:poolr_vendor/src/providers.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

/// Board V1's sidebar footer shows the vendor in vetting, Clearcall Ltd.
final _clearcall = vendorIdentityProvider.overrideWithValue(
  const VendorIdentity(
    businessName: 'Clearcall Ltd',
    shortName: 'Clearcall',
    country: 'United Kingdom',
    currency: 'GBP',
  ),
);

void main() {
  testWidgets('shows the five stages, the request and the answers', (tester) async {
    await pumpVendorApp(tester, location: Routes.vetting);
    expect(find.text("Clearcall's application"), findsOneWidget);
    for (final text in [
      '1. Application',
      'Done 28 Nov',
      '2. Identity and company',
      'Done 29 Nov',
      '3. Product review',
      'In progress · due 4 Dec',
      '4. Terms check',
      'Next',
      '5. Approved, Vetted badge',
      'Then your first pool',
      'We need one thing from you',
      'A test account for our reviewer',
      'What the review looks at',
      'Are all costs inside one price, with no extra fees?',
      'Clearcall Ltd',
      'United Kingdom',
      'Business phones',
      'Verified',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('Poolr Vendor Team', findRichText: true), findsOneWidget);
  });

  testWidgets('Add test login and Edit application stay on the page', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.vetting);
    await tester.tap(find.text('Add test login'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit application'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.vetting);
    expect(find.text('Add test login'), findsOneWidget);
  });

  testWidgets('phone: stacks without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.vetting, size: phone);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Edit application'), 200);
    expect(find.text('Edit application'), findsOneWidget);
  });

  testWidgets('golden: board V1 on a computer', (tester) async {
    await pumpVendorApp(tester, location: Routes.vetting, overrides: [_clearcall]);
    await expectScreen(tester, 'vetting');
  });

  wireTests();
}

Map<String, Object?> _declined() => clearcallVettingJson()
  ..['status'] = 'declined'
  ..['decided_at'] = '2026-12-03T12:00:00Z'
  ..['decision_note'] =
      'Your listing says calls are unlimited, but the plan caps them at 1,000 minutes. '
      'You can apply again once the listing matches the plan.';

void _answer(FakePoolrApi api, Map<String, Object?> json) => api.onRpc('vendor_vetting_status', (_) => json);

void wireTests() {
  group('vendor_vetting_status', () {
    test('maps the contract JSON onto board V1', () {
      final app = vettingFromJson(clearcallVettingJson());
      expect(app.tradingName, 'Clearcall');
      expect(app.status, 'vetting');
      expect(app.declined, isFalse);
      expect(app.decisionNote, isNull);
      expect(
        [for (final s in app.stages) s.title],
        [
          '1. Application',
          '2. Identity and company',
          '3. Product review',
          '4. Terms check',
          '5. Approved, Vetted badge',
        ],
      );
      expect(
        [for (final s in app.stages) s.note],
        ['Done 28 Nov', 'Done 29 Nov', 'In progress · due 4 Dec', 'Next', 'Then your first pool'],
      );
      expect(
        [for (final s in app.stages) s.state],
        [
          VettingStageState.done,
          VettingStageState.done,
          VettingStageState.current,
          VettingStageState.upcoming,
          VettingStageState.upcoming,
        ],
      );
      expect(app.requests.single.kind, 'test_login');
      expect(app.requests.single.title, 'A test account for our reviewer');
      expect(
        [for (final a in app.answers) '${a.label}: ${a.value}'],
        ['Company: Clearcall Ltd', 'Selling in: United Kingdom', 'Category: Business phones', 'Bank account: Verified'],
      );
      expect(app.contactName, 'Poolr Vendor Team');
      expect(app.replyHours, 24);
    });

    test('keeps the decision note only when declined, and copes with nulls', () {
      final declined = vettingFromJson(_declined());
      expect(declined.declined, isTrue);
      expect(declined.decisionNote, startsWith('Your listing says'));
      expect(declined.stages[2].note, 'Not approved');
      expect(declined.stages[3].note, '');

      final stray = vettingFromJson(clearcallVettingJson()..['decision_note'] = 'Should not show');
      expect(stray.decisionNote, isNull);

      final sparse = vettingFromJson({
        'business_name': 'Clearcall',
        'status': 'vetting',
        'stages': [
          {'key': 'application', 'label': 'Your application', 'status': 'done', 'done_at': null},
          {'key': 'identity_company', 'label': 'ID and company check', 'status': 'in_progress', 'due_at': null},
          {'key': 'product_review', 'label': 'Product review', 'status': 'next'},
          {'key': 'terms_check', 'label': 'Terms check', 'status': 'later'},
        ],
        'requests': <Object?>[],
        'answers': {'company': null, 'country': 'GB', 'category': null, 'bank_verified': false},
        'contact': {'name': 'Poolr vetting team', 'reply_hours': null},
      });
      expect([for (final s in sparse.stages) s.note], ['Done', 'In progress', 'Next', 'Later']);
      expect(sparse.requests, isEmpty);
      expect(
        [for (final a in sparse.answers) '${a.label}: ${a.value}'],
        ['Selling in: United Kingdom', 'Bank account: Not verified yet'],
      );
      expect(sparse.replyHours, isNull);
    });
  });

  testWidgets('reads vendor_vetting_status for the signed-in vendor', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.vetting);
    expect(
      app.api.calls.where((c) => c.$2 == 'vendor_vetting_status').map((c) => c.$3),
      everyElement({'p_vendor_id': sampleVendorId}),
    );
    expect(app.api.calls.where((c) => c.$2 == 'vendor_vetting_status'), isNotEmpty);
  });

  testWidgets('a failed load shows the could-not-load card, and Try again reloads', (tester) async {
    final app = await pumpVendorApp(
      tester,
      location: Routes.vetting,
      setUp: (api, _) => api.failRpc('vendor_vetting_status', 'NOT_ALLOWED'),
    );
    expect(find.text("We couldn't load this page"), findsOneWidget);
    registerVettingFixtures(app.api);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text("Clearcall's application"), findsOneWidget);
  });

  testWidgets('Add test login and Upload document call no backend yet', (tester) async {
    final app = await pumpVendorApp(
      tester,
      location: Routes.vetting,
      setUp: (api, _) {
        final json = clearcallVettingJson();
        (json['requests']! as List).add({
          'request_id': '5f0c2a1e-0000-4000-8000-00000000a002',
          'kind': 'document',
          'title': 'Your latest price list',
          'body': null,
          'created_at': '2026-12-02T10:00:00Z',
        });
        _answer(api, json);
      },
    );
    final before = app.api.calls.length;
    await tester.tap(find.text('Add test login'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upload document'));
    await tester.pumpAndSettle();
    // TODO(contract): no RPC for either action yet; update when they exist.
    expect(app.api.calls.length, before);
    expect(app.router.state.uri.path, Routes.vetting);
  });

  testWidgets('golden: declined, with the decision note as plain text', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.vetting,
      overrides: [_clearcall],
      setUp: (api, _) => _answer(api, _declined()),
    );
    expect(find.text('Your application was not approved'), findsOneWidget);
    expect(find.text('Add test login'), findsNothing);
    await expectScreen(tester, 'vetting_wire_declined');
  });

  testWidgets('golden: nothing needed from the vendor', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.vetting,
      overrides: [_clearcall],
      setUp: (api, _) => _answer(api, clearcallVettingJson()..['requests'] = <Object?>[]),
    );
    expect(find.text('Nothing needed from you right now'), findsOneWidget);
    await expectScreen(tester, 'vetting_wire_no_requests');
  });

  testWidgets('golden: more than one ask, with a document and a question', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.vetting,
      overrides: [_clearcall],
      setUp: (api, _) {
        final json = clearcallVettingJson();
        (json['requests']! as List).addAll([
          {
            'request_id': '5f0c2a1e-0000-4000-8000-00000000a002',
            'kind': 'document',
            'title': 'Your latest price list',
            'body': 'A PDF or a link to the page on your website is fine.',
            'created_at': '2026-12-02T10:00:00Z',
          },
          {
            'request_id': '5f0c2a1e-0000-4000-8000-00000000a003',
            'kind': 'question',
            'title': 'Do you charge for porting a number?',
            'body': 'Please reply to your vetting contact.',
            'created_at': '2026-12-03T10:00:00Z',
          },
        ]);
        _answer(api, json);
      },
    );
    expect(find.text('We need three things from you'), findsOneWidget);
    await expectScreen(tester, 'vetting_wire_requests');
  });
}
