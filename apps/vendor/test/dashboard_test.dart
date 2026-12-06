import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/dashboard/dashboard_data.dart';
import 'package:poolr_vendor/src/features/dashboard/dashboard_fixtures.dart';
import 'package:poolr_vendor/src/features/dashboard/dashboard_repository.dart';
import 'package:poolr_vendor/src/providers.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

/// Signs in as a support teammate: the backend leaves out money.
void asSupport(FakePoolrApi api) {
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
  api.onRpc('vendor_dashboard', (_) {
    final j = sampleDashboardJson();
    j['next_payouts'] = <Object?>[];
    j['todos'] = [
      for (final t in j['todos'] as List)
        {...(t as Map<String, Object?>), if (t.containsKey('amount_minor')) 'amount_minor': null},
    ];
    return j;
  });
}

/// A vendor approved this month: no grade, no figures, nothing to do.
Map<String, dynamic> newVendorJson() => {
  'grade': null,
  'score': null,
  'next_grade': {
    'grade': 'requires_improvement',
    'at_score': 40,
    'points_needed': 40,
    'tip': null,
    'perks': <String>[],
  },
  'fee_bps': 1000,
  'renewals': {'renewed': null, 'total': null, 'pct': null, 'platform_pct': 81},
  'first_reply_hours': {'value': null},
  'on_time': {'delivered': 0, 'total': 0, 'unit_label': 'set-ups'},
  'strikes': {'count': 0, 'clean_since': DateTime.utc(2026, 11, 20).toIso8601String()},
  'pools_needing_you': <Object?>[],
  'next_payouts': <Object?>[],
  'todos': <Object?>[],
  'member_quotes': <Object?>[],
};

void main() {
  testWidgets('dashboard: greeting, Stamp of Trust and key figures from the board', (tester) async {
    await pumpVendorApp(tester, location: Routes.dashboard);
    expect(find.text('Saturday 5 December'), findsOneWidget);
    expect(find.text('Good evening, Payflow'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
    expect(find.text('74 / 100'), findsOneWidget);
    expect(find.text('Outstanding at 85'), findsOneWidget);
    expect(find.text('11 points to Outstanding'), findsOneWidget);
    for (final t in ['90%', '22 hrs', '100%', '0', '28 of 31 · above average', 'Clean since March']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('£1,026.00'), findsOneWidget);
    // As drawn on the board.
    expect(find.text('Tue 9 December'), findsOneWidget);
    expect(find.text('Tue 16 December'), findsOneWidget);
    expect(find.text('"Took two days to hear back at month end."'), findsOneWidget);
  });

  testWidgets("dashboard: greeting uses the vendor's short name", (tester) async {
    await pumpVendorApp(
      tester,
      overrides: [
        vendorIdentityProvider.overrideWithValue(
          const VendorIdentity(businessName: 'Acme Ltd', shortName: 'Acme', country: 'United Kingdom', currency: 'GBP'),
        ),
      ],
    );
    expect(find.text('Good evening, Acme'), findsOneWidget);
  });

  for (final (label, path) in [
    ('Edit your deal', Routes.deal),
    ('All 9 pools', Routes.pools),
    ('Reply (asked 9 hrs ago)', Routes.pool('pool-7')),
    ('Send a thank-you', Routes.pools),
    ('See payouts and holds', Routes.payouts),
  ]) {
    testWidgets('dashboard: "$label" goes to $path', (tester) async {
      final app = await pumpVendorApp(tester);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(app.router.state.uri.path, path);
    });
  }

  testWidgets('dashboard: board golden (computer)', (tester) async {
    await pumpVendorApp(tester, location: Routes.dashboard, size: desktop);
    await expectScreen(tester, 'dashboard');
  });

  testWidgets('dashboard: fits a phone without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.dashboard, size: phone);
    expect(tester.takeException(), isNull);
    expect(find.text('Good evening, Payflow'), findsOneWidget);
    await tester.drag(find.text('Good evening, Payflow'), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('wired to vendor_dashboard', () {
    test('repository maps the contract JSON into the board V2 view models', () {
      final d = VendorDashboard.fromJson(sampleDashboardJson());
      final data = dashboardFromContract(d, now: boardTime, canSeeMoney: true);
      expect(data.trust.grade, 'Good');
      expect(data.trust.score, 74);
      expect(data.trust.nextGrade, 'Outstanding');
      expect(data.trust.nextGradeAt, 85);
      expect(data.trust.pointsToNext, 11);
      expect(data.trust.nextGradePerks, 'At Outstanding: fee drops from 10% to 7% · payouts in 2 days · top placement');
      expect([for (final s in data.stats) s.value], ['90%', '22 hrs', '100%', '0']);
      expect(data.stats[0].note, '28 of 31 · above average');
      expect(data.stats[0].noteTone, DashTone.green);
      expect(data.stats[2].note, '186 of 186 payroll runs');
      expect(data.stats[3].note, 'Clean since March');
      expect([for (final p in data.pools) p.status], ['Forming', 'Question waiting', 'Renewing in 14 days']);
      expect(data.pools[0].action, 'Nothing, starts at 3');
      expect(data.pools[1].action, 'Reply (asked 9 hrs ago)');
      expect(data.pools[1].actionRoute, Routes.pool('pool-7'));
      expect(data.pools[2].actionRoute, Routes.pools);
      expect([for (final p in data.payouts!) p.amountMinor], [102600, 68400]);
      expect(data.payouts!.first.scheduledFor, DateTime(2025, 12, 9));
      expect(
        [for (final q in data.quotes) q.who],
        ['Hair salon, Leeds', 'Vet practice, Harrogate', 'Dental practice, Leeds'],
      );
      expect([for (final q in data.quotes) q.happy], [true, true, false]);
    });

    test('null amounts and nulls from the support role never become £0', () {
      final j = sampleDashboardJson();
      j['next_payouts'] = [
        {'scheduled_for': '2025-12-09', 'amount_minor': null, 'currency': 'GBP'},
      ];
      final d = VendorDashboard.fromJson(j);
      expect(d.nextPayouts, isEmpty);
      expect(dashboardFromContract(d, now: boardTime, canSeeMoney: false).payouts, isNull);
    });

    test('quote label is the business type alone when the town is null', () {
      expect(quoteWho(const QuoteRow(text: 'x', businessType: 'Café', town: null, tone: 'good')), 'Café');
      expect(quoteWho(const QuoteRow(text: 'x', businessType: 'Café', town: 'York', tone: 'bad')), 'Café, York');
    });

    test('a vendor at the top grade has no next grade or advice', () {
      final j = sampleDashboardJson()
        ..['grade'] = 'outstanding'
        ..['score'] = 91
        ..['next_grade'] = null;
      final t = dashboardFromContract(VendorDashboard.fromJson(j), now: boardTime, canSeeMoney: true).trust;
      expect(t.grade, 'Outstanding');
      expect(t.nextGrade, isNull);
      expect(t.biggestWin, isNull);
    });

    testWidgets('reads vendor_dashboard for the current vendor', (tester) async {
      final app = await pumpVendorApp(tester, location: Routes.dashboard);
      final reads = app.api.calls.where((c) => c.$2 == 'vendor_dashboard').toList();
      expect(reads, isNotEmpty);
      expect(reads.first.$3, {'p_vendor_id': sampleVendorId});
    });

    testWidgets('a failed read shows the plain could-not-load card, and Try again reads again', (tester) async {
      final app = await pumpVendorApp(
        tester,
        location: Routes.dashboard,
        setUp: (api, _) => api.failRpc('vendor_dashboard', 'NOT_ALLOWED'),
      );
      expect(find.text("We couldn't load this page"), findsOneWidget);
      registerDashboardFixtures(app.api);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Good evening, Payflow'), findsOneWidget);
    });

    testWidgets('quotes card is hidden when there are no quotes', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.dashboard,
        setUp: (api, _) => api.onRpc('vendor_dashboard', (_) => sampleDashboardJson()..['member_quotes'] = <Object?>[]),
      );
      expect(find.text('What members said this month'), findsNothing);
    });

    testWidgets('member quotes are plain text, labelled by business type when the town is null', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.dashboard,
        setUp: (api, _) => api.onRpc(
          'vendor_dashboard',
          (_) => sampleDashboardJson()
            ..['member_quotes'] = [
              {
                'text': 'See **this** <a href="https://x.test">link</a>',
                'business_type': 'Café',
                'town': null,
                'tone': 'bad',
              },
            ],
        ),
      );
      expect(find.text('"See **this** <a href="https://x.test">link</a>"'), findsOneWidget);
      expect(find.text('Café'), findsOneWidget);
    });

    testWidgets('support role: no payouts card and no £0 anywhere', (tester) async {
      await pumpVendorApp(tester, location: Routes.dashboard, size: desktop, setUp: (api, _) => asSupport(api));
      expect(find.text('Next payouts'), findsNothing);
      expect(find.text('See payouts and holds'), findsNothing);
      expect(find.textContaining('£0'), findsNothing);
      expect(find.text('Pools that need you'), findsOneWidget);
      await expectScreen(tester, 'dashboard_wire_support');
    });

    testWidgets('new vendor: not graded, no figures, nothing needs them', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.dashboard,
        size: desktop,
        setUp: (api, _) => api.onRpc('vendor_dashboard', (_) => newVendorJson()),
      );
      expect(find.text('Not graded yet'), findsOneWidget);
      expect(find.text('Not enough members yet'), findsOneWidget);
      expect(find.text('None due yet'), findsOneWidget);
      expect(find.text('No pools need you right now.'), findsOneWidget);
      expect(find.text('No payouts scheduled yet.'), findsOneWidget);
      expect(find.text('What members said this month'), findsNothing);
      expect(find.textContaining('£0'), findsNothing);
      await expectScreen(tester, 'dashboard_wire_new_vendor');
    });

    testWidgets('top grade: no next-grade marker or advice panel', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.dashboard,
        size: desktop,
        setUp: (api, _) => api.onRpc(
          'vendor_dashboard',
          (_) => sampleDashboardJson()
            ..['grade'] = 'outstanding'
            ..['score'] = 91
            ..['next_grade'] = null,
        ),
      );
      expect(find.text('Outstanding'), findsOneWidget);
      expect(find.textContaining('points to'), findsNothing);
      await expectScreen(tester, 'dashboard_wire_top_grade');
    });

    testWidgets('pool row links use the pool id from the backend', (tester) async {
      final app = await pumpVendorApp(
        tester,
        location: Routes.dashboard,
        setUp: (api, _) => api.onRpc('vendor_dashboard', (_) {
          final j = sampleDashboardJson();
          ((j['pools_needing_you'] as List)[1] as Map)['pool_id'] = '0f1e2d3c-0000-4000-8000-000000000007';
          return j;
        }),
      );
      await tester.tap(find.text('Reply (asked 9 hrs ago)'));
      await tester.pumpAndSettle();
      expect(app.router.state.uri.path, Routes.pool('0f1e2d3c-0000-4000-8000-000000000007'));
    });
  });
}
