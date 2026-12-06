import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/deals/deal_screen.dart';
import 'package:poolr_member/src/features/pools/next_pool_providers.dart';
import 'package:poolr_member/src/features/pools/next_pool_screen.dart';
import 'package:poolr_member/src/features/pools/pledge_sheet.dart';

import 'helpers.dart';

/// Fails every waitlist request, as the backend does with `NOT_ALLOWED`.
class _RefusingRepository extends MockNextPoolRepository {
  @override
  Future<int> joinWaitlist(String dealId) async => throw StateError('NOT_ALLOWED');
}

void main() {
  const route = '/deal/d_shieldbox/next';

  testWidgets('shows the full pool and the next pool, as on the board', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: route);
    expect(find.byType(NextPoolPage), findsOneWidget);
    expect(find.text('Shieldbox'), findsOneWidget);
    expect(
      find.text(
        'Pool 3 is full. 5 businesses are paying £20. The next business to join starts Pool 4, '
        'with the same prices and terms.',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.text('£28 /month at 3', findRichText: true), findsOneWidget);
    expect(find.text('Outstanding'), findsOneWidget);
    expect(find.text('Usually £40 · down to £20 at 5'), findsOneWidget);
    expect(find.text('Pool 4 · 1 joined'), findsOneWidget);
    expect(find.text('2 more to unlock £28, 30% off'), findsOneWidget);
    expect(
      find.text("If a seat frees up, it's offered to businesses waiting, Pro members first. You'd pay £20."),
      findsOneWidget,
    );
    expect(find.text('Join Pool 4 for free'), findsOneWidget);
    expect(find.text('Nobody is charged until 3 businesses join.'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('"Tell me if a seat frees up" joins the waiting list', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: route);
    await tester.tap(find.text('Tell me if a seat frees up'));
    await tester.pumpAndSettle();
    expect(find.text('Tell me if a seat frees up'), findsNothing);
    expect(find.text("You're on the list. We'll tell you if a seat frees up."), findsOneWidget);
  });

  testWidgets('already waiting: shows that instead of the link', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: route,
      overrides: [
        nextPoolRepositoryProvider.overrideWithValue(MockNextPoolRepository(waitingFor: {'d_shieldbox'})),
      ],
    );
    expect(find.text("You're on the list. We'll tell you if a seat frees up."), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('a refused waitlist request says so and keeps the link', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: route,
      overrides: [nextPoolRepositoryProvider.overrideWithValue(_RefusingRepository())],
    );
    await tester.tap(find.text('Tell me if a seat frees up'));
    await tester.pumpAndSettle();
    expect(find.text("We couldn't add you to the list. Please try again."), findsOneWidget);
    expect(find.text('Tell me if a seat frees up'), findsOneWidget);
  });

  testWidgets('"Join Pool 4 for free" opens the pledge sheet for Pool 4', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: route);
    await tester.tap(find.text('Join Pool 4 for free'));
    await tester.pumpAndSettle();
    final sheet = tester.widget<PledgeSheet>(find.byType(PledgeSheet));
    expect(sheet.listing.openPool.number, 4);
    expect(sheet.listing.deal.id, 'd_shieldbox');
  });

  testWidgets('a deal with no full pool shows the deal page', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/deal/d_payflow/next');
    expect(find.byType(NextPoolPage), findsNothing);
    expect(find.byType(DealView), findsOneWidget);
  });
}
