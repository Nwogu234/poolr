import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/deal/deal_fixtures.dart';
import 'package:poolr_vendor/src/features/deal/deal_repository.dart';
import 'package:poolr_vendor/src/features/deal/deal_screen.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart' hide pumpVendorApp;
import 'helpers.dart' as h show pumpVendorApp;

/// The portal with the Deals board's own sample deal (the shared sample
/// backend answers vendor_pools and vendor_dashboard with the Pools and
/// Dashboard boards' data).
Future<VendorTestApp> pumpVendorApp(
  WidgetTester tester, {
  String location = '/dashboard',
  Size size = desktop,
  void Function(FakePoolrApi api, FakeAuthRepository auth)? setUp,
}) => h.pumpVendorApp(
  tester,
  location: location,
  size: size,
  setUp: (api, auth) {
    registerDealFixtures(api);
    setUp?.call(api, auth);
  },
);

void main() {
  testWidgets('shows the Payflow deal as on the board', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    expect(find.byType(DealScreen), findsOneWidget);
    expect(find.text('Your Payflow deal'), findsOneWidget);
    expect(find.text('£55'), findsOneWidget);
    expect(find.text('£38'), findsOneWidget); // field
    expect(find.textContaining('£38 /month, all in', findRichText: true), findsOneWidget);
    expect(find.text('3 businesses join'), findsOneWidget);
    expect(find.text('A full pool of 5 at £30, for 12 months:'), findsOneWidget);
    expect(find.text('£1,800'), findsOneWidget);
    expect(find.text('−£180'), findsOneWidget);
    expect(find.text('£1,620'), findsOneWidget);
    expect(find.textContaining('save 31%', findRichText: true), findsOneWidget);
    expect(find.textContaining('£650 over 2 years', findRichText: true), findsOneWidget);
  });

  testWidgets('golden: deal', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await expectScreen(tester, 'deal');
  });

  testWidgets('pool size and preview switchers work', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await tester.tap(find.bySemanticsLabel('Pool starts when 4 businesses have joined'));
    await tester.pump();
    expect(find.text('4 businesses join'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Preview with 5 businesses in the pool'));
    await tester.pump();
    expect(find.text('£30'), findsOneWidget); // field
    expect(find.textContaining('£30 /month, all in', findRichText: true), findsOneWidget);
    expect(find.textContaining('save 45%', findRichText: true), findsOneWidget);
  });

  testWidgets('earnings follow the 5 business price', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await tester.enterText(find.bySemanticsLabel('5 businesses'), '£25');
    await tester.pump();
    expect(find.text('A full pool of 5 at £25, for 12 months:'), findsOneWidget);
    expect(find.text('£1,500'), findsOneWidget);
    expect(find.text('−£150'), findsOneWidget);
    expect(find.text('£1,350'), findsOneWidget);
  });

  testWidgets('a bigger pool cannot cost more than a smaller one', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await tester.enterText(find.bySemanticsLabel('4 businesses'), '£40');
    await tester.pump();
    expect(
      find.text(
        "Prices can only go down as a pool grows. The 4 businesses price can't be higher than the 3 businesses price.",
      ),
      findsOneWidget,
    );
    expect(tester.widget<PoolrButton>(find.byType(PoolrButton)).onPressed, isNull);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await expectScreen(tester, 'deal_price_error');

    await tester.enterText(find.bySemanticsLabel('4 businesses'), '£36');
    await tester.pump();
    expect(find.textContaining('Prices can only go down as a pool grows. The'), findsNothing);
    expect(tester.widget<PoolrButton>(find.byType(PoolrButton)).onPressed, isNotNull);
  });

  testWidgets('save changes marks the deal saved until the next change', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await tester.tap(find.text('Save changes'));
    await tester.pump();
    expect(tester.widget<PoolrButton>(find.byType(PoolrButton)).onPressed, isNull);
    await tester.tap(find.bySemanticsLabel('Pool starts when 2 businesses have joined'));
    await tester.pump();
    expect(tester.widget<PoolrButton>(find.byType(PoolrButton)).onPressed, isNotNull);
  });

  testWidgets('+ Add adds an included item', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await tester.tap(find.bySemanticsLabel('Add something included'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'Year-end reports');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Year-end reports'), findsOneWidget);
    expect(find.text('+ Add'), findsOneWidget);
  });

  testWidgets('fits a phone without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal, size: phone);
    expect(find.text('Your Payflow deal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('wired to the backend', () {
    test('maps vendor_pools, vendor_dashboard and the products row into the deal', () async {
      final api = sampleBackend().api;
      registerDealFixtures(api);
      final record = (await DealRepository(api).load(sampleVendorId))!;
      final deal = record.deal;
      expect(record.productId, sampleDealProductId);
      expect(deal.name, 'Payflow');
      expect(deal.summary, 'Payroll for teams up to 50');
      expect(deal.grade, StampGrade.good);
      expect(deal.currency, 'GBP');
      expect(deal.normalPriceMinor, 5500);
      expect(deal.tierPricesMinor, {3: 3800, 4: 3400, 5: 3000});
      expect(deal.startAt, 3);
      expect(deal.termMonths, 12);
      expect(deal.priceAfterMinor, 5500);
      expect(deal.noticeDays, 30);
      expect(deal.includes, hasLength(4));
      expect(deal.feeBps, 1000);
      expect(deal.renewalsInTen, 9);
      expect(record.regions, ['GB']);
      expect(record.product['kind'], 'software');
      expect(record.product.containsKey('id'), isFalse);

      final selects = api.calls.where((c) => c.$1 == 'select').toList();
      expect(selects.map((c) => c.$2), ['products', 'product_regions']);
      expect(selects.first.$3['columns'], DealRepository.productColumns);
      expect(selects.first.$3['columns'], isNot(contains('*')));
      expect(api.calls.where((c) => c.$1 == 'rpc' && c.$2 == 'vendor_pools').single.$3, {
        'p_vendor_id': sampleVendorId,
      });
      expect(api.calls.where((c) => c.$1 == 'rpc' && c.$2 == 'vendor_dashboard').single.$3, {
        'p_vendor_id': sampleVendorId,
      });
    });

    test('nullable fields stay safe', () {
      final record = DealRepository.mapDeal(
        product: {
          'product_id': 'p1',
          'name': 'Tidy',
          'status': 'draft',
          'start_at': 4,
          'normal_price_minor': 2000,
          'currency': 'GBP',
          'tiers': [
            {'seats': 4, 'price_minor': 1600},
          ],
        },
        dashboard: {
          'grade': null,
          'fee_bps': 1200,
          'renewals': {'renewed': null, 'total': null, 'pct': null, 'platform_pct': null},
        },
        row: const {},
        regions: const [],
      );
      final deal = record.deal;
      expect(deal.grade, StampGrade.vetted);
      expect(deal.summary, '');
      expect(deal.includes, isEmpty);
      expect(deal.renewalsInTen, isNull);
      expect(deal.priceAfterMinor, 2000);
      expect(deal.tierPricesMinor, {4: 1600});
      expect(deal.startAt, 4);
    });

    test('a vendor with no product has no deal', () async {
      final api = sampleBackend().api;
      registerDealFixtures(api);
      api.onRpc('vendor_pools', (_) => {'products': <Object>[], 'pools': <Object>[]});
      expect(await DealRepository(api).load(sampleVendorId), isNull);
    });

    testWidgets('shows the load failure when vendor_pools fails', (tester) async {
      await pumpVendorApp(tester, location: Routes.deal, setUp: (api, _) => api.failRpc('vendor_pools', 'NOT_ALLOWED'));
      expect(find.text("We couldn't load this page"), findsOneWidget);
      expect(find.text('Your Payflow deal'), findsNothing);
    });

    testWidgets('Save changes calls save_product with the edited deal', (tester) async {
      final app = await pumpVendorApp(tester, location: Routes.deal);
      await tester.enterText(find.bySemanticsLabel('5 businesses'), '£28');
      await tester.tap(find.bySemanticsLabel('Pool starts when 4 businesses have joined'));
      await tester.pump();
      app.api.calls.clear();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      final save = app.api.calls.where((c) => c.$2 == 'save_product').single;
      expect(save.$1, 'rpc');
      expect(save.$3['p_vendor_id'], sampleVendorId);
      expect(save.$3['p_tiers'], [
        {'seats': 4, 'price_minor': 3400},
        {'seats': 5, 'price_minor': 2800},
      ]);
      expect(save.$3['p_regions'], ['GB']);
      final product = save.$3['p_product']! as Map<String, Object?>;
      expect(product['id'], sampleDealProductId);
      expect(product['name'], 'Payflow');
      expect(product['normal_price_minor'], 5500);
      expect(product['start_at'], 4);
      expect(product['summary'], 'Payroll for teams up to 50');
      expect(product['term'], 'fixed');
      expect(product['term_months'], 12);
      expect(product['notice_days'], 30);
      expect(product['includes'], hasLength(4));
      // The page reads the deal again after saving.
      expect(app.api.calls.where((c) => c.$2 == 'vendor_pools'), isNotEmpty);
      expect(tester.widget<PoolrButton>(find.byType(PoolrButton)).onPressed, isNull);
    });

    testWidgets('a refused save shows the backend hint', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.deal,
        setUp: (api, _) =>
            api.failRpc('save_product', 'WRONG_STATE', hint: 'Pause the deal or wait for review before editing.'),
      );
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Pause the deal or wait for review before editing.'), findsOneWidget);
      expect(tester.widget<PoolrButton>(find.byType(PoolrButton)).onPressed, isNotNull);
      await expectScreen(tester, 'deal_wire_save_error');

      await tester.tap(find.bySemanticsLabel('Pool starts when 4 businesses have joined'));
      await tester.pump();
      expect(find.text('Pause the deal or wait for review before editing.'), findsNothing);
    });

    testWidgets('a refusal without a hint gets a plain sentence', (tester) async {
      await pumpVendorApp(tester, location: Routes.deal, setUp: (api, _) => api.failRpc('save_product', 'NOT_ALLOWED'));
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Only the owner can change the deal.'), findsOneWidget);
    });

    testWidgets('golden: no deal yet', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.deal,
        setUp: (api, _) => api.onRpc('vendor_pools', (_) => {'products': <Object>[], 'pools': <Object>[]}),
      );
      expect(find.text("You don't have a deal on Poolr yet."), findsOneWidget);
      await expectScreen(tester, 'deal_wire_empty');
    });

    testWidgets('golden: no renewals yet', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.deal,
        setUp: (api, _) => api.onRpc(
          'vendor_dashboard',
          (_) => {
            'grade': 'good',
            'fee_bps': 1000,
            'renewals': {'renewed': 0, 'total': 0, 'pct': null, 'platform_pct': null},
          },
        ),
      );
      expect(find.textContaining('If members renew, each one is worth about', findRichText: true), findsOneWidget);
      await expectScreen(tester, 'deal_wire_no_renewals');
    });
  });
}
