import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/data/admin_api.dart';
import 'package:poolr_admin/src/data/admin_errors.dart';
import 'package:poolr_admin/src/data/fake_admin_api.dart';
import 'package:poolr_admin/src/features/vendors/vendors_data.dart';
import 'package:poolr_admin/src/features/vendors/vendors_fixtures.dart';
import 'package:poolr_admin/src/routes.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'helpers.dart';

void main() {
  String path(TestAdmin app) => app.router.routerDelegate.currentConfiguration.uri.path;

  testWidgets('A5 shows vendors, slots, demand and connect pools', (tester) async {
    await pumpAdminApp(tester, location: Routes.vendors);
    expect(find.text('Vendors and categories'), findsOneWidget);
    expect(find.text('Payflow Ltd'), findsOneWidget);
    expect(find.text('UK · US'), findsOneWidget);
    expect(find.text('Outstanding'), findsOneWidget);
    expect(find.text('Requires improvement'), findsOneWidget);
    expect(find.text('Vetted'), findsOneWidget);
    expect(find.text('–'), findsOneWidget);
    expect(find.text('7%'), findsOneWidget);
    expect(find.text('Category slots · UK'), findsOneWidget);
    expect(find.text('3 of 4'), findsOneWidget);
    expect(find.textContaining('Cyber insurance · 38 searches, 2 member pools'), findsOneWidget);
    expect(find.textContaining('Bookkeeping, US · 17 pledges'), findsOneWidget);
    expect(find.text('Tallyroll'), findsOneWidget);
  });

  testWidgets('country filter narrows the vendor list', (tester) async {
    await pumpAdminApp(tester, location: Routes.vendors);
    await tester.tap(find.byTooltip('Choose a country'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('US').last);
    await tester.pumpAndSettle();
    expect(find.text('Ledgerly'), findsOneWidget);
    expect(find.text('Payflow Ltd'), findsNothing);
    expect(find.text('Brightline'), findsNothing);

    await tester.tap(find.byTooltip('Choose a country'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UK').last);
    await tester.pumpAndSettle();
    expect(find.text('Ledgerly'), findsOneWidget);
    expect(find.text('Payflow Ltd'), findsOneWidget);
    expect(find.text('Brightline'), findsOneWidget);
  });

  testWidgets('Change slots goes to Rules and countries (admins)', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.vendors, staff: samAdmin);
    await tester.tap(find.text('Change slots'));
    await tester.pumpAndSettle();
    expect(path(app), Routes.rules);
  });

  testWidgets('Invite Tallyroll to apply goes to Vetting', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.vendors);
    await tester.tap(find.text('Invite Tallyroll to apply'));
    await tester.pumpAndSettle();
    expect(path(app), Routes.vetting);
  });

  testWidgets('Invite vendors to apply gives feedback and stays on the page', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.vendors);
    await tester.tap(find.text('Invite vendors to apply'));
    await tester.pump();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(path(app), Routes.vendors);
  });

  testWidgets('narrow window stacks the cards', (tester) async {
    await pumpAdminApp(tester, location: Routes.vendors, size: const Size(700, 1800));
    expect(find.text('Listed vendors'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Demand with no vendor')).dy,
      greaterThan(tester.getTopLeft(find.text('Listed vendors')).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('A5 meets tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.vendors);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  group('wired to the admin API', () {
    test('repository maps the contract JSON to models', () async {
      final api = FakeAdminApi();
      final data = await VendorsRepository(api).overview();

      expect(data.vendors, hasLength(5));
      final ledgerly = data.vendors.firstWhere((v) => v.name == 'Ledgerly');
      expect(ledgerly.id, 'ven_ledgerly');
      expect(ledgerly.countries, ['UK', 'US']);
      expect(ledgerly.grade, StampGrade.outstanding);
      expect(ledgerly.feeLabel, '7%');
      final nimbus = data.vendors.firstWhere((v) => v.name == 'Nimbus HR');
      expect(nimbus.grade, StampGrade.requiresImprovement);
      expect(nimbus.strikes, 3);
      final brightline = data.vendors.firstWhere((v) => v.name == 'Brightline');
      expect(brightline.grade, StampGrade.vetted);
      expect(brightline.score, isNull);
      expect(data.vendors.first.feeLabel, '10%');

      expect(data.slotsCountry, 'UK');
      expect(data.slots.map((s) => '${s.category} ${s.slotsUsed}/${s.maxVendors} ${s.waitlist}'), [
        'Payroll 3/3 4',
        'Accounting 3/4 1',
        'Business phones 2/3 2',
      ]);
      expect(data.slots.first.categoryId, 'cat_payroll');

      expect(data.gaps.map((g) => g.label), [
        'Cyber insurance · 38 searches, 2 member pools',
        'EV fleet charging · 21 searches',
        'Bookkeeping, US · 17 pledges',
      ]);

      expect(data.connect.first.vendor, 'Tallyroll');
      expect(data.connect.first.invites, 8);
      expect(data.connect.first.website, 'https://tallyroll.example');
    });

    test('grades and fees map from the contract values', () {
      expect(gradeFromContract('vetted'), StampGrade.vetted);
      expect(gradeFromContract('good'), StampGrade.good);
      expect(gradeFromContract('inadequate'), StampGrade.inadequate);
      expect(gradeFromContract(null), StampGrade.vetted);
      ListedVendor fee(int bps) => ListedVendor.fromJson({
        'id': 'v',
        'name': 'V',
        'category': 'C',
        'countries': ['UK'],
        'fee_bps': bps,
      });
      expect(fee(1200).feeLabel, '12%');
      expect(fee(750).feeLabel, '7.5%');
    });

    testWidgets('all four reads take the side menu country', (tester) async {
      final api = FakeAdminApi();
      await pumpAdminApp(tester, location: Routes.vendors, overrides: [adminApiProvider.overrideWithValue(api)]);
      Map<String, Object?> lastParams(String fn) => api.calls.lastWhere((c) => c.$1 == fn).$2;

      expect(lastParams('admin_vendors'), {'p_country_code': null, 'p_status': 'approved'});
      expect(lastParams('admin_categories'), {'p_country_code': null});
      expect(lastParams('unmet_demand'), {'p_country_code': null, 'p_days': 30});
      expect(lastParams('connect_demand'), {'p_country_code': null});

      await tester.tap(find.byTooltip('Choose a country'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('US').last);
      await tester.pumpAndSettle();

      expect(lastParams('admin_vendors'), {'p_country_code': 'US', 'p_status': 'approved'});
      expect(lastParams('admin_categories'), {'p_country_code': 'US'});
      expect(lastParams('unmet_demand'), {'p_country_code': 'US', 'p_days': 30});
      expect(lastParams('connect_demand'), {'p_country_code': 'US'});
      expect(find.text('Category slots · US'), findsOneWidget);
      expect(find.text('No categories set up here yet.'), findsOneWidget);

      // Nothing on A5 writes: Change slots belongs to Rules.
      expect(api.calls.any((c) => c.$1 == 'set_category_slots'), isFalse);
    });

    testWidgets('shows a quiet loading line, then the page', (tester) async {
      final gate = Completer<Object?>();
      final api = FakeAdminApi(extra: {'admin_vendors': (_) => gate.future});
      await pumpAdminApp(tester, location: Routes.vendors, overrides: [adminApiProvider.overrideWithValue(api)]);
      expect(find.text('Loading vendors…'), findsOneWidget);
      expect(find.text('Listed vendors'), findsNothing);

      gate.complete([
        {
          'id': 'ven_x',
          'name': 'Xero Payroll',
          'status': 'approved',
          'country_code': 'UK',
          'category': 'Payroll',
          'countries': ['UK'],
          'grade': 'inadequate',
          'score': 31,
          'strikes': 2,
          'fee_bps': 1500,
          'approved_at': '2025-01-01T00:00:00Z',
        },
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Loading vendors…'), findsNothing);
      expect(find.text('Xero Payroll'), findsOneWidget);
      expect(find.text('Inadequate'), findsOneWidget);
      expect(find.text('15%'), findsOneWidget);
    });

    testWidgets('an error reads plainly and Try again reloads', (tester) async {
      var fail = true;
      final api = FakeAdminApi(
        extra: {
          'admin_categories': (p) {
            if (fail) throw const AdminApiException('RATE_LIMITED');
            return vendorsFixtures['admin_categories']!(p);
          },
        },
      );
      await pumpAdminApp(tester, location: Routes.vendors, overrides: [adminApiProvider.overrideWithValue(api)]);
      expect(find.text(adminErrorMessage(const AdminApiException('RATE_LIMITED'))), findsOneWidget);
      expect(find.text('Listed vendors'), findsNothing);

      fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsNothing);
      expect(find.text('3 of 4'), findsOneWidget);
    });

    testWidgets('a connect pool website is never shown or linked', (tester) async {
      await pumpAdminApp(tester, location: Routes.vendors);
      expect(find.textContaining('tallyroll.example'), findsNothing);
      expect(find.textContaining('sumup.example'), findsNothing);
      // The only links in the connect card are the invite one.
      expect(find.text('Tallyroll'), findsOneWidget);
      expect(find.ancestor(of: find.text('Tallyroll'), matching: find.byType(InkWell)), findsNothing);
    });
  });
}
