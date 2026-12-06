import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

  testWidgets('evidence links show a snackbar, not a real link', (tester) async {
    await pumpAdminApp(tester, location: Routes.vetting);
    await tester.tap(find.bySemanticsLabel('Stripe ID and selfie, evidence for Director matches ID'));
    await tester.pump();
    expect(find.text('Opens a short-lived secure link once connected'), findsOneWidget);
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
      expect(r.checks, hasLength(7));
      expect(r.checks.first.check, 'Company active, Companies House');
      expect(r.checks.first.result, CheckResult.pass);
      expect(r.checks.first.evidence.single.label, 'No. 13998201, since 2022');
      expect(r.checks[4].result, CheckResult.youCheck);
      expect(r.checks[4].evidence.first.path, '$vettingSampleVendorId/test-login.pdf');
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
      expect(api.calls.map((c) => c.$1), [
        'table:vendors',
        'table:vetting_applications',
        'vetting_company_check',
        'admin_categories',
        'fixture:vetting_ai_precheck',
      ]);
      expect(api.calls[2].$2, {'p_vendor_id': vettingSampleVendorId});
      expect(api.calls[3].$2, {'p_country_code': null});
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
    final vendors = Completer<Object?>();
    final base = FakeAdminApi();
    final api = FakeAdminApi(extra: {'table:vendors': (p) => vendors.future});
    final app = await pumpAdminApp(
      tester,
      location: Routes.vetting,
      overrides: [adminApiProvider.overrideWithValue(api)],
    );
    expect(find.text('Loading the application…'), findsOneWidget);
    expect(find.text("Review Clearcall's application"), findsNothing);
    vendors.complete(await base.rpc('table:vendors', {'id': vettingSampleVendorId}));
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

  testWidgets('Ask for something first calls vetting_advance with the current stage', (tester) async {
    final api = FakeAdminApi();
    await pumpAdminApp(tester, location: Routes.vetting, overrides: [adminApiProvider.overrideWithValue(api)]);
    await tester.enterText(find.byType(TextField), 'Please add support hours.');
    await tester.tap(find.text('Send to Clearcall'));
    await tester.pumpAndSettle();
    final call = api.calls.singleWhere((c) => c.$1 == 'vetting_advance');
    expect(call.$2, {
      'p_vendor_id': vettingSampleVendorId,
      'p_to_stage': 'product_review',
      'p_note': 'Please add support hours.',
    });
    expect(api.calls.where((c) => c.$1 == 'vetting_decide'), isEmpty);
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
    expect(api.calls.where((c) => c.$1 == 'table:vendors' && c.$2.containsKey('id')), hasLength(2));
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
    final api = FakeAdminApi(extra: {'vetting_advance': (p) => throw const AdminApiException('WRONG_STATE')});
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
}
