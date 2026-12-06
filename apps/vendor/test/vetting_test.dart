import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/payouts/bank_check.dart';
import 'package:poolr_vendor/src/features/payouts/bank_check_fixtures.dart';
import 'package:poolr_vendor/src/features/vetting/test_login_dialog.dart';
import 'package:poolr_vendor/src/features/vetting/test_login_fixtures.dart';
import 'package:poolr_vendor/src/features/vetting/test_login_repository.dart';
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

  testWidgets('Add test login opens the dialog; Edit application stays on the page', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.vetting);
    await tester.tap(find.text('Add test login'));
    await tester.pumpAndSettle();
    expect(find.byType(TestLoginDialog), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(TestLoginDialog), findsNothing);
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
      final app = vettingFromJson(clearcallVettingJson(), bankCheck: BankCheckStatus.match);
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
      // No bank check (support, or it couldn't be read): no bank row.
      expect([for (final a in sparse.answers) '${a.label}: ${a.value}'], ['Selling in: United Kingdom']);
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

  testWidgets('Upload document calls no backend yet', (tester) async {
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
    await tester.tap(find.text('Upload document'));
    await tester.pumpAndSettle();
    // TODO(contract): no RPC for uploading vetting documents yet.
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

  group('bank account answer follows the bank check, not bank_verified', () {
    test('wording per status', () {
      String? bank(BankCheckStatus? status) {
        final app = vettingFromJson(clearcallVettingJson(), bankCheck: status);
        return app.answers.where((a) => a.label == 'Bank account').map((a) => a.value).firstOrNull;
      }

      expect(bank(BankCheckStatus.match), 'Verified');
      expect(bank(BankCheckStatus.needed), "Waiting for Poolr's bank check");
      expect(bank(BankCheckStatus.noMatch), "The bank name didn't match: please check your details");
      expect(bank(BankCheckStatus.closeMatch), "The bank name didn't match: please check your details");
      expect(bank(BankCheckStatus.unavailable), "Your bank can't run the check: Poolr will contact you");
      expect(bank(BankCheckStatus.noBank), isNull);
      expect(bank(null), isNull);
      // bank_verified true is ignored when the bank check isn't a match.
      expect(
        vettingFromJson(clearcallVettingJson(), bankCheck: BankCheckStatus.needed).answers.last.value,
        isNot('Verified'),
      );
    });

    testWidgets('golden: the bank name did not match', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.vetting,
        overrides: [_clearcall],
        setUp: (api, _) => registerBankCheckFixtures(api, status: 'no_match'),
      );
      expect(find.text("The bank name didn't match: please check your details"), findsOneWidget);
      expect(find.text('Verified'), findsNothing);
      await expectScreen(tester, 'vetting_wire_bank_no_match');
    });

    testWidgets('no bank yet: no bank row', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.vetting,
        setUp: (api, _) => registerBankCheckFixtures(api, status: 'no_bank'),
      );
      expect(find.text('Bank account'), findsNothing);
      expect(find.text('Verified'), findsNothing);
    });

    testWidgets('support: the bank check is not read and no bank row shows', (tester) async {
      final app = await pumpVendorApp(tester, location: Routes.vetting, setUp: (api, _) => _asRole(api, 'support'));
      expect(app.api.calls.where((c) => c.$2 == 'vendor_bank_check_status'), isEmpty);
      expect(find.text('Bank account'), findsNothing);
      expect(find.text("Clearcall's application"), findsOneWidget);
    });

    testWidgets('a failed bank check read only hides the bank row', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.vetting,
        setUp: (api, _) => api.failRpc('vendor_bank_check_status', 'NETWORK'),
      );
      expect(find.text("Clearcall's application"), findsOneWidget);
      expect(find.text('Bank account'), findsNothing);
    });
  });

  group('test login', () {
    const value = 'reviewer@clearcall.example.com / Poolr-Review-2026';

    testWidgets('golden: the dialog, with autocorrect and suggestions off', (tester) async {
      await pumpVendorApp(tester, location: Routes.vetting, overrides: [_clearcall]);
      await tester.tap(find.text('Add test login'));
      await tester.pumpAndSettle();
      expect(find.text('Test login for our reviewer'), findsOneWidget);
      expect(find.text('Never shown back to you. Deleted 30 days after vetting.'), findsOneWidget);
      final field = tester.widget<TextField>(
        find.descendant(of: find.byType(TestLoginDialog), matching: find.byType(TextField)),
      );
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.enableIMEPersonalizedLearning, isFalse);
      expect(field.maxLines, greaterThan(1));
      await expectScreen(tester, 'vetting_wire_test_login_dialog');
    });

    testWidgets('Save sends set_vendor_test_login, then shows "Saved on" without the value', (tester) async {
      final app = await pumpVendorApp(tester, location: Routes.vetting, overrides: [_clearcall]);
      expect(find.textContaining('Saved on'), findsNothing);
      await tester.tap(find.text('Add test login'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: find.byType(TestLoginDialog), matching: find.byType(TextField)),
        value,
      );
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(app.api.calls.where((c) => c.$2 == 'set_vendor_test_login').single.$3, {
        'p_vendor_id': sampleVendorId,
        'p_value': value,
      });
      expect(find.byType(TestLoginDialog), findsNothing);
      expect(find.text('Saved on 5 December'), findsOneWidget);
      expect(find.text('Remove'), findsOneWidget);
      // Never shown back.
      expect(find.textContaining('reviewer@clearcall.example.com'), findsNothing);
      // Saving closes the request: the page reads its status again.
      expect(app.api.calls.where((c) => c.$2 == 'vendor_vetting_status').length, greaterThan(1));
      await expectScreen(tester, 'vetting_wire_test_login_saved');
    });

    testWidgets('Remove sends delete_vendor_test_login and the line goes', (tester) async {
      final app = await pumpVendorApp(
        tester,
        location: Routes.vetting,
        setUp: (api, _) => registerTestLoginFixtures(api, saved: true),
      );
      expect(find.text('Saved on 5 December'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(app.api.calls.where((c) => c.$2 == 'delete_vendor_test_login').single.$3, {'p_vendor_id': sampleVendorId});
      expect(find.textContaining('Saved on'), findsNothing);
    });

    testWidgets('card or bank details: the server refuses and its hint shows', (tester) async {
      const hint = "Test logins can't include card or bank details.";
      final app = await pumpVendorApp(
        tester,
        location: Routes.vetting,
        setUp: (api, _) => api.failRpc('set_vendor_test_login', 'INVALID_INPUT', hint: hint),
      );
      await tester.tap(find.text('Add test login'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: find.byType(TestLoginDialog), matching: find.byType(TextField)),
        'Card 4242 4242 4242 4242',
      );
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text(hint), findsOneWidget);
      expect(find.byType(TestLoginDialog), findsOneWidget);
      expect(app.api.calls.where((c) => c.$2 == 'set_vendor_test_login'), hasLength(1));
    });

    testWidgets('Save: a hint with any code but INVALID_INPUT is ignored', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.vetting,
        setUp: (api, _) => api.failRpc('set_vendor_test_login', 'INTERNAL', hint: 'raw server text'),
      );
      await tester.tap(find.text('Add test login'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: find.byType(TestLoginDialog), matching: find.byType(TextField)),
        value,
      );
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('raw server text'), findsNothing);
      expect(find.text("We couldn't save the test login. Please try again."), findsOneWidget);
    });

    testWidgets('Remove: a hint with any code but INVALID_INPUT is ignored', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.vetting,
        setUp: (api, _) {
          registerTestLoginFixtures(api, saved: true);
          api.failRpc('delete_vendor_test_login', 'NOT_ALLOWED', hint: 'raw server text');
        },
      );
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.text('raw server text'), findsNothing);
      expect(find.text('Only the owner can remove the test login.'), findsOneWidget);
    });

    testWidgets('Remove: an INVALID_INPUT hint shows', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.vetting,
        setUp: (api, _) {
          registerTestLoginFixtures(api, saved: true);
          api.failRpc('delete_vendor_test_login', 'INVALID_INPUT', hint: 'Nothing to remove.');
        },
      );
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing to remove.'), findsOneWidget);
    });

    testWidgets('Save stays off until something is typed', (tester) async {
      final app = await pumpVendorApp(tester, location: Routes.vetting);
      await tester.tap(find.text('Add test login'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(app.api.calls.where((c) => c.$2 == 'set_vendor_test_login'), isEmpty);
    });

    testWidgets('only the owner: others see a plain sentence and no Remove', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.vetting,
        overrides: [_clearcall],
        setUp: (api, _) {
          _asRole(api, 'support');
          registerTestLoginFixtures(api, saved: true);
        },
      );
      expect(find.text('Add test login'), findsNothing);
      expect(find.text('Only the owner can add the test login.'), findsOneWidget);
      expect(find.text('Saved on 5 December'), findsOneWidget);
      expect(find.text('Remove'), findsNothing);
      await expectScreen(tester, 'vetting_wire_test_login_not_owner');
    });

    test('status mapping', () {
      final s = TestLoginStatus.fromJson({'saved': true, 'saved_at': sampleTestLoginSavedAt});
      expect(s.saved, isTrue);
      expect(s.savedAt, DateTime.parse(sampleTestLoginSavedAt).toLocal());
      final none = TestLoginStatus.fromJson(null);
      expect((none.saved, none.savedAt), (false, null));
    });
  });
}

void _asRole(FakePoolrApi api, String role) => api.onRpc(
  'my_vendors',
  (_) => [
    {
      'vendor_id': sampleVendorId,
      'business_name': 'Clearcall Ltd',
      'trading_name': 'Clearcall',
      'country_code': 'GB',
      'currency': 'GBP',
      'status': 'vetting',
      'role': role,
    },
  ],
);
