import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/account/standing_providers.dart';
import 'package:poolr_member/src/routes.dart';

import '../helpers.dart';

/// Goldens for "Your standing": the board, plus the other levels (off-canvas).
void main() {
  testWidgets('your standing', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.standing);
    await expectScreen(tester, 'standing');
  });

  Future<void> level(WidgetTester tester, MemberStanding s, String name) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.standing,
      overrides: [standingRepositoryProvider.overrideWithValue(MockStandingRepository(standing: s))],
    );
    await expectScreen(tester, name);
  }

  testWidgets(
    'new member (off-canvas)',
    (tester) => level(
      tester,
      const MemberStanding(
        businessName: 'Bright Dental Ltd',
        level: Standing.member,
        onTimeMonths: 2,
        paymentsOnTime: 2,
        paymentsDue: 2,
        poolsCompletedOrIn: 1,
        leftWithReplacement: 0,
        poolsLeft: 0,
        problemsRaised: 0,
        problemsUpheld: 0,
        lostChargebacks: 0,
      ),
      'standing_member',
    ),
  );

  testWidgets(
    'long-standing with a missed payment and lost chargeback (off-canvas)',
    (tester) => level(
      tester,
      const MemberStanding(
        businessName: 'Bright Dental Ltd',
        level: Standing.longStanding,
        onTimeMonths: 14,
        paymentsOnTime: 25,
        paymentsDue: 26,
        poolsCompletedOrIn: 4,
        leftWithReplacement: 1,
        poolsLeft: 2,
        problemsRaised: 2,
        problemsUpheld: 1,
        lostChargebacks: 1,
      ),
      'standing_long_standing',
    ),
  );
}
