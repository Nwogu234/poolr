import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_vendor/src/features/dashboard/dashboard_fixtures.dart';
import 'package:poolr_vendor/src/features/dashboard/dashboard_repository.dart';
import 'package:poolr_vendor/src/features/today/today_data.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'dashboard_test.dart' show asSupport, newVendorJson;
import 'helpers.dart';

void main() {
  testWidgets('phone: shows the day, three tasks, the Stamp of Trust and two figures', (tester) async {
    await pumpVendorApp(tester, location: Routes.today, size: phone);
    expect(find.text('Payflow · Saturday'), findsOneWidget);
    expect(find.text('3 things today'), findsOneWidget);
    expect(find.text('Reply to Glow Studio'), findsOneWidget);
    // The todo has no pool label or asker; the time comes from the pool row.
    expect(find.text('asked 9 hrs ago'), findsOneWidget);
    expect(find.text('Mark setup done'), findsOneWidget);
    expect(find.text('Releases £122.40'), findsOneWidget);
    expect(find.text('Answer a dispute'), findsOneWidget);
    expect(find.text('Bean There · by Wed 10 Dec'), findsOneWidget);
    expect(find.text('Stamp of Trust'), findsOneWidget);
    expect(find.text('74 / 100 · Good', findRichText: true), findsOneWidget);
    // The same next_grade.tip as the Dashboard's advice panel.
    expect(find.textContaining('Your biggest win is support.'), findsOneWidget);
    expect(find.text('£1,026'), findsOneWidget);
    expect(find.text('Tue 9 Dec'), findsOneWidget);
    expect(find.text('38'), findsOneWidget);
    expect(find.text('in 9 pools'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (label, path) in [
    ('Reply to Glow Studio', '/pools/pool-7'),
    ('Mark setup done', Routes.payouts),
    ('Answer a dispute', Routes.disputes),
  ]) {
    testWidgets('tapping "$label" opens $path', (tester) async {
      final app = await pumpVendorApp(tester, location: Routes.today, size: phone);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(app.router.state.uri.path, path);
    });
  }

  testWidgets('computer: renders beside the sidebar without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.today, size: desktop);
    expect(find.text('3 things today'), findsOneWidget);
    expect(find.text('Poolr for vendors'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('golden: phone board M2', (tester) async {
    await pumpVendorApp(tester, location: Routes.today, size: phone);
    await expectScreen(tester, 'today');
  });

  group('wired to vendor_dashboard', () {
    test('todos map to Today rows with the ids from the backend', () {
      final d = VendorDashboard.fromJson(sampleDashboardJson());
      final data = todayFromContract(d, now: boardTime, canSeeMoney: true);
      expect([for (final t in data.tasks) t.title], ['Reply to Glow Studio', 'Mark setup done', 'Answer a dispute']);
      expect(
        [for (final t in data.tasks) t.detail],
        ['asked 9 hrs ago', 'Releases £122.40', 'Bean There · by Wed 10 Dec'],
      );
      expect([for (final t in data.tasks) t.route], [Routes.pool('pool-7'), Routes.payouts, Routes.disputes]);
      expect(data.trust.score, 74);
      expect(data.trust.grade, 'Good');
      expect(data.nextPayoutAmountMinor, 102600);
      expect(data.nextPayoutScheduledFor, DateTime(2025, 12, 9));
    });

    test('support: no payout, and a setup row without an amount shows what to set up', () {
      final j = sampleDashboardJson()..['next_payouts'] = <Object?>[];
      j['todos'] = [
        {
          'kind': 'confirm_setup',
          'pool_id': 'p1',
          'seat_id': 's1',
          'title': 'Set up Glow Studio (Pool 7)',
          'due_at': null,
          'amount_minor': null,
        },
        {'kind': 'something_new', 'title': 'Ignored'},
      ];
      final data = todayFromContract(VendorDashboard.fromJson(j), now: boardTime, canSeeMoney: false);
      expect(data.showPayout, isFalse);
      expect(data.nextPayoutAmountMinor, isNull);
      expect(data.tasks.single.detail, 'Set up Glow Studio (Pool 7)');
    });

    testWidgets('a reply todo opens the pool named by its pool_id', (tester) async {
      const poolId = '0f1e2d3c-0000-4000-8000-000000000007';
      final app = await pumpVendorApp(
        tester,
        location: Routes.today,
        size: phone,
        setUp: (api, _) => api.onRpc('vendor_dashboard', (_) {
          final j = sampleDashboardJson();
          j['todos'] = [
            {...((j['todos'] as List).first as Map<String, Object?>), 'pool_id': poolId},
          ];
          return j;
        }),
      );
      expect(find.text('1 thing today'), findsOneWidget);
      await tester.tap(find.text('Reply to Glow Studio'));
      await tester.pumpAndSettle();
      expect(app.router.state.uri.path, Routes.pool(poolId));
    });

    testWidgets('a failed read shows the plain could-not-load card', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.today,
        size: phone,
        setUp: (api, _) => api.failRpc('vendor_dashboard', 'NOT_ALLOWED'),
      );
      expect(find.text("We couldn't load this page"), findsOneWidget);
    });

    testWidgets('support role: no Next payout figure and no £0', (tester) async {
      await pumpVendorApp(tester, location: Routes.today, size: phone, setUp: (api, _) => asSupport(api));
      expect(find.text('Next payout'), findsNothing);
      expect(find.textContaining('£'), findsNothing);
      expect(find.text('Set up Glow Studio (Pool 7)'), findsOneWidget);
      await expectScreen(tester, 'today_wire_support');
    });

    testWidgets('new vendor: nothing to do and no payout scheduled', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.today,
        size: phone,
        setUp: (api, _) => api.onRpc('vendor_dashboard', (_) => newVendorJson()),
      );
      expect(find.text('Nothing to do today'), findsOneWidget);
      expect(find.text('Nothing scheduled'), findsOneWidget);
      expect(find.textContaining('£0'), findsNothing);
      await expectScreen(tester, 'today_wire_empty');
    });
  });
}
