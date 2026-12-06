import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/auth/staff_session.dart';
import 'package:poolr_admin/src/data/admin_api.dart';
import 'package:poolr_admin/src/data/fake_admin_api.dart';
import 'package:poolr_admin/src/features/vetting/vetting_data.dart';
import 'package:poolr_admin/src/features/vetting/vetting_fixtures.dart';
import 'package:poolr_admin/src/providers.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('A2 shows the checklist, summary, category and decision', (tester) async {
    await pumpAdminApp(tester, location: Routes.vetting);
    expect(find.text("Review Clearcall's application"), findsOneWidget);
    expect(find.text('Vetting · Clearcall Ltd · UK'), findsOneWidget);
    expect(find.text('Pass'), findsNWidgets(4));
    expect(find.text('You check'), findsNWidgets(2));
    expect(find.text('Missing'), findsOneWidget);
    expect(find.text('Not in the listing'), findsOneWidget);
    expect(find.textContaining('Small UK business phone provider'), findsOneWidget);
    expect(find.text('Claude can be wrong. Open the evidence before deciding.'), findsOneWidget);
    expect(find.text('Category: business phones'), findsOneWidget);
    expect(find.text("Please add your support hours to the listing. Then we'll list you."), findsOneWidget);
  });

  testWidgets("Claude's evidence notes show a snackbar, not a real link", (tester) async {
    await pumpAdminApp(tester, location: Routes.vetting);
    await tester.tap(find.bySemanticsLabel('Stripe ID and selfie, evidence for Director matches ID'));
    await tester.pump();
    expect(find.text("This is Claude's note. There is no file to open."), findsOneWidget);
  });

  testWidgets('decision radios: Ask is selected first, taps change it', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.vetting);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Ask for something first')).flagsCollection.isChecked,
      CheckedState.isTrue,
    );
    await tester.tap(find.text('Approve and list'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Approve and list')).flagsCollection.isChecked,
      CheckedState.isTrue,
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Ask for something first')).flagsCollection.isChecked,
      isNot(CheckedState.isTrue),
    );
    handle.dispose();
  });

  testWidgets('Send to Clearcall confirms and goes back to the risk queue', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.vetting);
    await tester.enterText(find.byType(TextField), 'Please add support hours.');
    await tester.tap(find.text('Send to Clearcall'));
    await tester.pumpAndSettle();
    expect(find.text('Sent to Clearcall: Ask for something first.'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.queue);
  });

  testWidgets('asking with an empty note is stopped', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.vetting);
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Send to Clearcall'));
    await tester.pumpAndSettle();
    expect(find.text('Add a note for Clearcall first.'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.vetting);
  });

  testWidgets('narrow window stacks the columns', (tester) async {
    await pumpAdminApp(tester, location: Routes.vetting, size: const Size(700, 1600));
    expect(find.text('Decision'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A2 meets tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.vetting);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  group('repository', () {
    test('maps the contract JSON to the review', () async {
      final api = FakeAdminApi();
      final r = await VettingRepository(api).load(vettingSampleVendorId);
      expect(r.vendorId, vettingSampleVendorId);
      expect(r.businessName, 'Clearcall Ltd');
      expect(r.shortName, 'Clearcall');
      expect(r.countryCode, 'UK');
      expect(r.stage, 'product_review');
      expect(r.testLoginSaved, isTrue);
      expect(r.checks, hasLength(7));
      expect(r.checks.first.check, 'Company active, Companies House');
      expect(r.checks.first.result, CheckResult.pass);
      expect(r.checks.first.evidence.single.label, 'No. 13998201, since 2022');
      expect(r.checks[4].result, CheckResult.youCheck);
      expect(r.checks[4].evidence.first.isTestLogin, isTrue);
      expect(r.checks[4].evidence.first.path, isNull);
      expect(r.checks.last.result, CheckResult.missing);
      expect(r.checks.last.note, 'Not in the listing');
      expect(r.claudeSummary, startsWith('Small UK business phone provider'));
      expect(r.category!.name, 'business phones');
      expect(r.category!.slotsUsed, 2);
      expect(r.category!.maxVendors, 3);
      expect(r.category!.searches, 61);
      expect(r.category!.pledgesWaiting, 9);
      expect(r.category!.waitlistAfter, 2);
      expect(r.suggestedDecision, VettingDecision.ask);
      expect(r.suggestedNote, "Please add your support hours to the listing. Then we'll list you.");
      expect(api.calls.map((c) => c.$1), ['vetting_review', 'vetting_company_check', 'admin_categories']);
      expect(api.calls[0].$2, {'p_vendor_id': vettingSampleVendorId});
      expect(api.calls[1].$2, {'p_vendor_id': vettingSampleVendorId});
      expect(api.calls[2].$2, {'p_country_code': null});
    });

    test('with no vendor given, opens the one waiting longest', () async {
      final api = FakeAdminApi();
      await VettingRepository(api).load(null);
      expect(api.calls.map((c) => c.$1).take(2), ['table:vendors', 'vetting_review']);
      expect(api.calls[0].$2, {'status': 'vetting', 'order': 'created_at.asc', 'limit': 1});
      expect(api.calls[1].$2, {'p_vendor_id': vettingSampleVendorId});
    });

    test('maps a review before Claude has run, with files and no test login', () async {
      final base = FakeAdminApi();
      final review = (await base.rpc('vetting_review', {'p_vendor_id': vettingSampleVendorId})).asMap;
      final api = FakeAdminApi(
        extra: {
          'vetting_review': (p) => {
            ...review,
            'stage': null,
            'ai_precheck': null,
            'test_login_saved': false,
            'vendor': {...review['vendor'].asMap, 'trading_name': null, 'category': 'Something else'},
          },
        },
      );
      final r = await VettingRepository(api).load(vettingSampleVendorId);
      expect(r.shortName, 'Clearcall Ltd');
      expect(r.stage, isNull);
      expect(r.testLoginSaved, isFalse);
      expect(r.checks.single.check, 'Company active, Companies House');
      expect(r.claudeSummary, '');
      expect(r.category, isNull);
      expect(r.suggestedDecision, VettingDecision.ask);
      expect(r.suggestedNote, '');
    });

    test('bank check calls send the contract params', () async {
      final api = FakeAdminApi();
      final repo = VettingRepository(api);
      final status = await repo.bankCheckStatus(vettingSampleVendorId);
      expect((status.label, status.canReveal, status.last4), ('Not checked yet', true, '5678'));
      final d = await repo.revealBankForCheck(vettingSampleVendorId);
      expect(
        (d.checkId, d.sortCodeShown, d.accountNumber, d.payeeName),
        ('sample-bank-check-1', '11-22-33', '12345678', 'Clearcall Ltd'),
      );
      final saved = await repo.recordBankCheck(d.checkId, result: BankCheckResult.match);
      expect((saved.result, saved.payoutsAllowed), (BankCheckResult.match, true));
      expect(api.calls.map((c) => c.$2), [
        {'p_vendor_id': vettingSampleVendorId},
        {'p_vendor_id': vettingSampleVendorId},
        {'p_check_id': 'sample-bank-check-1', 'p_result': 'match', 'p_name_returned': null, 'p_note': null},
      ]);
      expect(api.calls.map((c) => c.$1), [
        'vendor_bank_check_status',
        'reveal_vendor_bank_for_check',
        'record_vendor_bank_check',
      ]);
    });

    test('bank check status words', () {
      String label(String s, {bool onFile = true}) =>
          BankCheckStatus.fromJson({'status': s, 'number_on_file': onFile}).label;
      expect(label('no_bank'), 'No bank account added yet');
      expect(label('needed'), 'Not checked yet');
      expect(label('match'), 'Match');
      expect(label('close_match'), 'Close match');
      expect(label('no_match'), 'No match');
      expect(label('unavailable'), "Couldn't check");
      expect(BankCheckStatus.fromJson({'status': 'match', 'number_on_file': true}).canReveal, isFalse);
      expect(BankCheckStatus.fromJson({'status': 'needed', 'number_on_file': false}).canReveal, isFalse);
      expect(BankCheckStatus.fromJson({'status': 'no_bank'}).canReveal, isFalse);
    });

    test('Companies House row covers not looked up, not found, inactive and a name mismatch', () {
      final notChecked = VettingCheck.fromCompanyCheck({'checked': false, 'company_number': '13998201'});
      expect((notChecked.result, notChecked.note), (CheckResult.youCheck, 'Not looked up yet'));
      final notFound = VettingCheck.fromCompanyCheck({'checked': true, 'found': false});
      expect((notFound.result, notFound.note), (CheckResult.missing, 'Not found at Companies House'));
      final dissolved = VettingCheck.fromCompanyCheck({
        'checked': true,
        'found': true,
        'active': false,
        'status': 'dissolved',
      });
      expect((dissolved.result, dissolved.note), (CheckResult.missing, 'Status: dissolved'));
      final mismatch = VettingCheck.fromCompanyCheck({
        'checked': true,
        'found': true,
        'active': true,
        'name_matches': false,
        'company_number': '13998201',
        'registered_name': 'OTHER CO LTD',
        'incorporated_on': '2022-03-14',
      });
      expect(mismatch.result, CheckResult.youCheck);
      expect(mismatch.evidence.map((e) => e.label), ['No. 13998201, since 2022', 'Registered as OTHER CO LTD']);
    });
  });

  testWidgets('the country filter goes to admin_categories', (tester) async {
    final api = FakeAdminApi();
    final app = await pumpAdminApp(
      tester,
      location: Routes.vetting,
      overrides: [adminApiProvider.overrideWithValue(api)],
    );
    app.container.read(countryFilterProvider.notifier).select(AdminCountry.uk);
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.$1 == 'admin_categories').last.$2, {'p_country_code': 'GB'});
  });

  testWidgets('a filter that leaves out the vendor country says so on the category card', (tester) async {
    final api = FakeAdminApi(
      extra: {
        'admin_categories': (p) => [
          {
            'id': 'sample-business-phones',
            'name': 'Business phones',
            'country_code': 'US',
            'max_vendors': 3,
            'waitlist_open': true,
            'slots_used': 0,
            'waitlist': 0,
            'searches_30d': 0,
            'pledges_waiting': 0,
          },
        ],
      },
    );
    await pumpAdminApp(tester, location: Routes.vetting, overrides: [adminApiProvider.overrideWithValue(api)]);
    expect(find.text('Not in the selected country. Choose All or UK to see slots and demand.'), findsOneWidget);
    expect(find.text('Decision'), findsOneWidget);
  });

  testWidgets('loading, then the application', (tester) async {
    final review = Completer<Object?>();
    final base = FakeAdminApi();
    final api = FakeAdminApi(extra: {'vetting_review': (p) => review.future});
    final app = await pumpAdminApp(
      tester,
      location: Routes.vetting,
      overrides: [adminApiProvider.overrideWithValue(api)],
    );
    expect(find.text('Loading the application…'), findsOneWidget);
    expect(find.text("Review Clearcall's application"), findsNothing);
    review.complete(await base.rpc('vetting_review', {'p_vendor_id': vettingSampleVendorId}));
    await tester.pumpAndSettle();
    expect(find.text('Loading the application…'), findsNothing);
    expect(find.text("Review Clearcall's application"), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.vetting);
  });

  testWidgets('a failed load shows a plain line and Try again reloads', (tester) async {
    var fail = true;
    final base = FakeAdminApi();
    final api = FakeAdminApi(
      extra: {
        'vetting_company_check': (p) {
          if (fail) throw const AdminApiException('NOT_ALLOWED');
          return base.rpc('vetting_company_check', p);
        },
      },
    );
    await pumpAdminApp(tester, location: Routes.vetting, overrides: [adminApiProvider.overrideWithValue(api)]);
    expect(find.text("You can't do this with your role, or your session has ended."), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text("Review Clearcall's application"), findsOneWidget);
  });

  testWidgets('Ask for something first calls request_vetting_info with the note', (tester) async {
    final api = FakeAdminApi();
    await pumpAdminApp(tester, location: Routes.vetting, overrides: [adminApiProvider.overrideWithValue(api)]);
    await tester.enterText(find.byType(TextField), 'Please add support hours.');
    await tester.tap(find.text('Send to Clearcall'));
    await tester.pumpAndSettle();
    final call = api.calls.singleWhere((c) => c.$1 == 'request_vetting_info');
    expect(call.$2, {
      'p_vendor_id': vettingSampleVendorId,
      'p_kind': 'other',
      'p_title': 'Please add this before we list you',
      'p_body': 'Please add support hours.',
    });
    expect(api.calls.where((c) => c.$1 == 'vetting_decide' || c.$1 == 'vetting_advance'), isEmpty);
  });

  testWidgets('Approve calls vetting_decide, then the page reloads when opened again', (tester) async {
    final api = FakeAdminApi();
    final app = await pumpAdminApp(
      tester,
      location: Routes.vetting,
      overrides: [adminApiProvider.overrideWithValue(api)],
    );
    await tester.tap(find.text('Approve and list'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Welcome to Poolr.  ');
    await tester.tap(find.text('Send to Clearcall'));
    await tester.pumpAndSettle();
    final call = api.calls.singleWhere((c) => c.$1 == 'vetting_decide');
    expect(call.$2, {'p_vendor_id': vettingSampleVendorId, 'p_approve': true, 'p_note': 'Welcome to Poolr.'});
    expect(find.text('Sent to Clearcall: Approve and list.'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.queue);
    await app.go(Routes.vetting);
    expect(api.calls.where((c) => c.$1 == 'vetting_review'), hasLength(2));
  });

  testWidgets('Decline calls vetting_decide with p_approve false', (tester) async {
    final api = FakeAdminApi();
    await pumpAdminApp(tester, location: Routes.vetting, overrides: [adminApiProvider.overrideWithValue(api)]);
    await tester.tap(find.text('Decline, with reasons'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Prices are not all-in.');
    await tester.tap(find.text('Send to Clearcall'));
    await tester.pumpAndSettle();
    final call = api.calls.singleWhere((c) => c.$1 == 'vetting_decide');
    expect(call.$2, {'p_vendor_id': vettingSampleVendorId, 'p_approve': false, 'p_note': 'Prices are not all-in.'});
    expect(find.text('Sent to Clearcall: Decline, with reasons.'), findsOneWidget);
  });

  testWidgets('RATE_LIMITED reads plainly and the page stays', (tester) async {
    final api = FakeAdminApi(extra: {'vetting_decide': (p) => throw const AdminApiException('RATE_LIMITED')});
    final app = await pumpAdminApp(
      tester,
      location: Routes.vetting,
      overrides: [adminApiProvider.overrideWithValue(api)],
    );
    await tester.tap(find.text('Approve and list'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to Clearcall'));
    await tester.pumpAndSettle();
    expect(find.text("You've reached the limit of 20 money decisions an hour. Try again later."), findsOneWidget);
    expect(find.textContaining('Sent to Clearcall'), findsNothing);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.vetting);
  });

  testWidgets('WRONG_STATE on Ask reads plainly and the page stays', (tester) async {
    final api = FakeAdminApi(extra: {'request_vetting_info': (p) => throw const AdminApiException('WRONG_STATE')});
    final app = await pumpAdminApp(
      tester,
      location: Routes.vetting,
      overrides: [adminApiProvider.overrideWithValue(api)],
    );
    await tester.tap(find.text('Send to Clearcall'));
    await tester.pumpAndSettle();
    expect(find.text('This has changed since you opened it. Refresh and try again.'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.vetting);
  });

  group('documents and test login', () {
    testWidgets('evidence that is a file shows its name only, no link', (tester) async {
      final base = FakeAdminApi();
      final review = (await base.rpc('vetting_review', {'p_vendor_id': vettingSampleVendorId})).asMap;
      final precheck = review['ai_precheck'].asMap;
      final api = FakeAdminApi(
        extra: {
          'vetting_review': (p) => {
            ...review,
            'ai_precheck': {
              ...precheck,
              'findings': [
                {
                  'check': 'Insurance',
                  'result': 'you_check',
                  'evidence': [
                    {'label': 'insurance.pdf', 'path': '$vettingSampleVendorId/insurance.pdf'},
                  ],
                },
              ],
            },
          },
        },
      );
      await pumpAdminApp(tester, location: Routes.vetting, overrides: [adminApiProvider.overrideWithValue(api)]);
      expect(find.text('insurance.pdf'), findsOneWidget);
      expect(find.bySemanticsLabel('insurance.pdf, evidence for Insurance'), findsNothing);
      await tester.tap(find.text('insurance.pdf'));
      await tester.pump();
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets("Show test login asks Confirm it's you, shows the value once, then forgets it", (tester) async {
      var calls = 0;
      final api = FakeAdminApi(
        extra: {
          'reveal_vendor_test_login': (p) {
            if (++calls == 1) throw const AdminApiException('REAUTH_REQUIRED');
            return {'value': 'tester@example.com / Example-1'};
          },
        },
      );
      await pumpAdminApp(tester, location: Routes.vetting, overrides: [adminApiProvider.overrideWithValue(api)]);
      await tester.tap(find.bySemanticsLabel('Show test login, evidence for Product works as described'));
      await tester.pumpAndSettle();
      expect(find.text("Confirm it's you"), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, '6-digit code'), '654321');
      await tester.pump();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(find.text('tester@example.com / Example-1'), findsOneWidget);
      expect(
        api.calls.where((c) => c.$1 == 'reveal_vendor_test_login').map((c) => c.$2),
        everyElement({'p_vendor_id': vettingSampleVendorId}),
      );
      expect(calls, 2);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('tester@example.com / Example-1'), findsNothing);
    });

    testWidgets('no saved test login: plain text and no reveal', (tester) async {
      final base = FakeAdminApi();
      final review = (await base.rpc('vetting_review', {'p_vendor_id': vettingSampleVendorId})).asMap;
      final api = FakeAdminApi(
        extra: {
          'vetting_review': (p) => {...review, 'test_login_saved': false},
        },
      );
      await pumpAdminApp(tester, location: Routes.vetting, overrides: [adminApiProvider.overrideWithValue(api)]);
      expect(find.text('Test login'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Show test login')), findsNothing);
      await tester.tap(find.text('Test login'));
      await tester.pumpAndSettle();
      expect(api.calls.where((c) => c.$1 == 'reveal_vendor_test_login'), isEmpty);
    });

    testWidgets('a saved test login Claude did not point to gets its own control', (tester) async {
      final base = FakeAdminApi();
      final review = (await base.rpc('vetting_review', {'p_vendor_id': vettingSampleVendorId})).asMap;
      final api = FakeAdminApi(
        extra: {
          'vetting_review': (p) => {...review, 'ai_precheck': null},
        },
      );
      await pumpAdminApp(tester, location: Routes.vetting, overrides: [adminApiProvider.overrideWithValue(api)]);
      await tester.tap(find.text('Show test login'));
      await tester.pumpAndSettle();
      expect(find.text('reviewer@clearcall.example / Example-Pass-1'), findsOneWidget);
    });
  });

  group('bank name check', () {
    const tall = Size(1440, 1600);
    final finance = StaffSession(
      userId: 'staff_finance',
      email: 'finance@poolr.example',
      name: 'Alex Example',
      role: StaffRole.finance,
      signedInAt: sam.signedInAt,
    );

    Future<TestAdmin> pump(WidgetTester tester, FakeAdminApi api, {StaffSession? staff}) => pumpAdminApp(
      tester,
      location: Routes.vetting,
      staff: staff ?? samAdmin,
      size: tall,
      overrides: [adminApiProvider.overrideWithValue(api)],
    );

    Future<void> reveal(WidgetTester tester) async {
      await tester.tap(find.text('Show bank details to check'));
      await tester.pumpAndSettle();
    }

    testWidgets('hidden for inspectors, and its status is not read', (tester) async {
      final api = FakeAdminApi();
      await pump(tester, api, staff: sam);
      expect(find.text('Bank name check'), findsNothing);
      expect(find.text('Show bank details to check'), findsNothing);
      expect(api.calls.where((c) => c.$1.contains('bank')), isEmpty);
    });

    testWidgets('finance sees the status and reveals the details', (tester) async {
      final api = FakeAdminApi();
      await pump(tester, api, staff: finance);
      expect(find.text('Bank name check'), findsOneWidget);
      expect(find.text('Not checked yet'), findsOneWidget);
      expect(find.text('Example Bank, account ending 5678'), findsOneWidget);
      expect(find.text('12345678'), findsNothing);
      expect(api.calls.singleWhere((c) => c.$1 == 'vendor_bank_check_status').$2, {
        'p_vendor_id': vettingSampleVendorId,
      });
      await reveal(tester);
      expect(find.text('Sort code: 11-22-33'), findsOneWidget);
      expect(find.text('Account number: 12345678'), findsOneWidget);
      expect(find.text('Payee name: Clearcall Ltd'), findsOneWidget);
      expect(find.text('Company number: 13998201'), findsOneWidget);
      expect(find.textContaining('in the name of'), findsNothing);
      expect(
        find.text(
          "Add this as a payee in Poolr's banking app using exactly this payee name. It is the company's "
          'registered name. Then note what the bank says about the name.',
        ),
        findsOneWidget,
      );
      expect(api.calls.singleWhere((c) => c.$1 == 'reveal_vendor_bank_for_check').$2, {
        'p_vendor_id': vettingSampleVendorId,
      });
    });

    testWidgets("reveal goes through Confirm it's you on REAUTH_REQUIRED, then retries", (tester) async {
      var calls = 0;
      final base = FakeAdminApi();
      final api = FakeAdminApi(
        extra: {
          'reveal_vendor_bank_for_check': (p) {
            if (++calls == 1) throw const AdminApiException('REAUTH_REQUIRED');
            return base.rpc('reveal_vendor_bank_for_check', p);
          },
        },
      );
      await pump(tester, api);
      await reveal(tester);
      expect(find.text("Confirm it's you"), findsOneWidget);
      expect(find.text('Account number: 12345678'), findsNothing);
      await tester.enterText(find.widgetWithText(TextField, '6-digit code'), '654321');
      await tester.pump();
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text('Account number: 12345678'), findsOneWidget);
    });

    testWidgets('backing out of Confirm it\'s you shows nothing', (tester) async {
      final api = FakeAdminApi(
        extra: {'reveal_vendor_bank_for_check': (p) => throw const AdminApiException('REAUTH_REQUIRED')},
      );
      await pump(tester, api);
      await reveal(tester);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Account number: 12345678'), findsNothing);
      expect(find.text("Confirm it's you to make this change."), findsOneWidget);
    });

    testWidgets('close match sends the name returned and the note, then shows the result', (tester) async {
      final api = FakeAdminApi();
      await pump(tester, api);
      await reveal(tester);
      expect(find.text('Name the bank returned'), findsNothing);
      await tester.tap(find.text('Close match'));
      await tester.pumpAndSettle();
      expect(find.text('Name the bank returned'), findsOneWidget);
      // Bank card fields come first (left column): name returned, note.
      await tester.enterText(find.byType(TextField).at(0), '  CLEARCALL LIMITED ');
      await tester.enterText(find.byType(TextField).at(1), 'Bank app said close match.');
      await tester.tap(find.text('Save result'));
      await tester.pumpAndSettle();
      expect(api.calls.singleWhere((c) => c.$1 == 'record_vendor_bank_check').$2, {
        'p_check_id': 'sample-bank-check-1',
        'p_result': 'close_match',
        'p_name_returned': 'CLEARCALL LIMITED',
        'p_note': 'Bank app said close match.',
      });
      expect(
        find.text('Saved: Close match (CLEARCALL LIMITED). Payouts stay paused until the name matches.'),
        findsOneWidget,
      );
      expect(find.text('Account number: 12345678'), findsNothing);
      // On open, after showing the details, and after saving.
      expect(api.calls.where((c) => c.$1 == 'vendor_bank_check_status'), hasLength(3));
    });

    testWidgets('match: payouts allowed, name returned not sent', (tester) async {
      final api = FakeAdminApi();
      await pump(tester, api);
      await reveal(tester);
      await tester.tap(find.text('Close match'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Typed then changed my mind');
      await tester.tap(find.text('Match').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save result'));
      await tester.pumpAndSettle();
      expect(api.calls.singleWhere((c) => c.$1 == 'record_vendor_bank_check').$2, {
        'p_check_id': 'sample-bank-check-1',
        'p_result': 'match',
        'p_name_returned': null,
        'p_note': null,
      });
      expect(find.text('Saved: Match. Payouts are allowed.'), findsOneWidget);
    });

    testWidgets('Save result waits for a choice', (tester) async {
      final api = FakeAdminApi();
      await pump(tester, api);
      await reveal(tester);
      await tester.tap(find.text('Save result'));
      await tester.pumpAndSettle();
      expect(api.calls.where((c) => c.$1 == 'record_vendor_bank_check'), isEmpty);
    });

    testWidgets('BANK_CHANGED says start again and clears the details', (tester) async {
      final api = FakeAdminApi(
        extra: {'record_vendor_bank_check': (p) => throw const AdminApiException('BANK_CHANGED', 'Server words')},
      );
      await pump(tester, api);
      await reveal(tester);
      await tester.tap(find.text("Couldn't check"));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save result'));
      await tester.pumpAndSettle();
      expect(api.calls.singleWhere((c) => c.$1 == 'record_vendor_bank_check').$2['p_result'], 'unavailable');
      expect(find.text('The bank details changed. Start again.'), findsOneWidget);
      expect(find.text('Account number: 12345678'), findsNothing);
      expect(find.text('Sort code: 11-22-33'), findsNothing);
      expect(find.text('Show bank details to check'), findsOneWidget);
    });

    testWidgets('RATE_LIMITED on reveal reads plainly', (tester) async {
      final api = FakeAdminApi(
        extra: {'reveal_vendor_bank_for_check': (p) => throw const AdminApiException('RATE_LIMITED')},
      );
      await pump(tester, api);
      await reveal(tester);
      expect(
        find.text(
          'These bank details have been shown the most times allowed (3). Ask the vendor to enter their bank details again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Account number: 12345678'), findsNothing);
    });

    testWidgets('RATE_LIMITED on save keeps the details to try later', (tester) async {
      final api = FakeAdminApi(
        extra: {'record_vendor_bank_check': (p) => throw const AdminApiException('RATE_LIMITED')},
      );
      await pump(tester, api);
      await reveal(tester);
      await tester.tap(find.text('No match'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save result'));
      await tester.pumpAndSettle();
      expect(find.text("You've reached the limit of 20 money decisions an hour. Try again later."), findsOneWidget);
      expect(find.text('Account number: 12345678'), findsOneWidget);
    });

    testWidgets('no number on file: no reveal button, ask the vendor instead', (tester) async {
      final api = FakeAdminApi(
        extra: {
          'vendor_bank_check_status': (p) => {'status': 'needed', 'number_on_file': false, 'last4': '5678'},
        },
      );
      await pump(tester, api);
      expect(find.text('Show bank details to check'), findsNothing);
      expect(find.text('Ask the vendor to enter their bank details again.'), findsOneWidget);
    });

    testWidgets('the revealed numbers are gone after leaving and reopening the page', (tester) async {
      final api = FakeAdminApi();
      final app = await pump(tester, api);
      await reveal(tester);
      expect(find.text('Account number: 12345678'), findsOneWidget);
      await app.go(Routes.queue);
      expect(find.textContaining('12345678'), findsNothing);
      await app.go(Routes.vetting);
      expect(find.text('Bank name check'), findsOneWidget);
      expect(find.textContaining('12345678'), findsNothing);
      expect(find.text('Show bank details to check'), findsOneWidget);
      expect(api.calls.where((c) => c.$1 == 'reveal_vendor_bank_for_check'), hasLength(1));
    });

    Map<String, FakeHandler> openCheck(int views) => {
      'bank_checks_needed': (_) => [
        {
          'vendor_id': vettingSampleVendorId,
          'open_check_id': 'open-check-7',
          'reveal_count': views,
          'revealed_by': 'Alex Example',
        },
      ],
    };

    testWidgets('no views yet: no count and no save-without-details link', (tester) async {
      await pump(tester, FakeAdminApi(), staff: finance);
      expect(find.textContaining('Details viewed'), findsNothing);
      expect(find.text('Already checked in the bank app? Save the result'), findsNothing);
    });

    testWidgets('shows how many times the details were viewed', (tester) async {
      await pump(tester, FakeAdminApi(extra: openCheck(2)), staff: finance);
      expect(find.text('Details viewed 2 of 3 times, last by Alex Example.'), findsOneWidget);
      expect(find.text('Show bank details to check'), findsOneWidget);
    });

    testWidgets('saves to the open check without showing the details again', (tester) async {
      final api = FakeAdminApi(extra: openCheck(1));
      await pump(tester, api, staff: finance);
      await tester.tap(find.text('Already checked in the bank app? Save the result'));
      await tester.pumpAndSettle();
      expect(find.text('Note what the bank said about the name when you added the payee.'), findsOneWidget);
      expect(find.textContaining('Account number'), findsNothing);
      await tester.tap(find.text('Match'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save result'));
      await tester.pumpAndSettle();
      expect(api.calls.where((c) => c.$1 == 'reveal_vendor_bank_for_check'), isEmpty);
      expect(api.calls.singleWhere((c) => c.$1 == 'record_vendor_bank_check').$2['p_check_id'], 'open-check-7');
      expect(find.text('Saved: Match. Payouts are allowed.'), findsOneWidget);
    });

    testWidgets('after 3 views: no reveal, but the result can still be saved', (tester) async {
      await pump(tester, FakeAdminApi(extra: openCheck(3)), staff: finance);
      expect(find.text('Show bank details to check'), findsNothing);
      expect(
        find.text(
          'These bank details have been shown the most times allowed (3). '
          'Save the result if you checked them, or ask the vendor to enter them again.',
        ),
        findsOneWidget,
      );
      expect(find.text('Already checked in the bank app? Save the result'), findsOneWidget);
    });

    testWidgets('a failing open-check read leaves the card working', (tester) async {
      await pump(
        tester,
        FakeAdminApi(extra: {'bank_checks_needed': (_) => throw const AdminApiException('NOT_ALLOWED')}),
        staff: finance,
      );
      expect(find.text('Not checked yet'), findsOneWidget);
      expect(find.text('Show bank details to check'), findsOneWidget);
    });
  });
}
