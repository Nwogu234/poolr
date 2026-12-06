import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/account/standing_providers.dart';
import 'package:poolr_member/src/routes.dart';

import 'helpers.dart';

MemberStanding _with({required Standing level, required int months, int lost = 0, int problems = 0, int upheld = 0}) =>
    MemberStanding(
      businessName: 'Bright Dental Ltd',
      level: level,
      onTimeMonths: months,
      paymentsOnTime: 3,
      paymentsDue: 3,
      poolsCompletedOrIn: 2,
      leftWithReplacement: 0,
      poolsLeft: 0,
      problemsRaised: problems,
      problemsUpheld: upheld,
      lostChargebacks: lost,
    );

void main() {
  testWidgets('shows the board example: Trusted, 4 months to Long-standing', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.standing);
    expect(find.text('Your standing'), findsOneWidget);
    expect(find.text('Bright Dental Ltd'), findsOneWidget);
    expect(find.text('Trusted member'), findsOneWidget);
    expect(find.text('4 more months of on-time payments to Long-standing'), findsOneWidget);
    expect(find.text('14 of 14'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('1 of 1'), findsOneWidget);
    expect(find.text('1, upheld'), findsOneWidget);
    expect(find.text('None'), findsOneWidget);
    expect(find.textContaining('Standing only drops for missed payments'), findsOneWidget);
  });

  testWidgets('a new member sees months to Trusted', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.standing,
      overrides: [
        standingRepositoryProvider.overrideWithValue(
          MockStandingRepository(standing: _with(level: Standing.member, months: 2)),
        ),
      ],
    );
    expect(find.text('Member'), findsWidgets);
    expect(find.text('4 more months of on-time payments to Trusted'), findsOneWidget);
  });

  testWidgets('Long-standing has no progress line', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.standing,
      overrides: [
        standingRepositoryProvider.overrideWithValue(
          MockStandingRepository(
            standing: _with(level: Standing.longStanding, months: 14, lost: 1, problems: 2, upheld: 1),
          ),
        ),
      ],
    );
    expect(find.text('Long-standing member'), findsOneWidget);
    expect(find.textContaining('more months'), findsNothing);
    expect(find.text('2, 1 upheld'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('one month to go reads in the singular', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.standing,
      overrides: [
        standingRepositoryProvider.overrideWithValue(
          MockStandingRepository(standing: _with(level: Standing.trusted, months: 11)),
        ),
      ],
    );
    expect(find.text('1 more month of on-time payments to Long-standing'), findsOneWidget);
  });

  test('progress and months to next level', () {
    expect(MockStandingRepository.brightDental.monthsToNext, 4);
    expect(_with(level: Standing.member, months: 3).progress, 0.5);
    expect(_with(level: Standing.longStanding, months: 20).monthsToNext, 0);
  });
}
