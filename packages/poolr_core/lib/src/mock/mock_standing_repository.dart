import '../models/pool.dart';
import '../models/standing.dart';
import '../repositories/standing_repository.dart';

/// Standing from the board: Bright Dental Ltd, Trusted, 4 months to go.
class MockStandingRepository implements StandingRepository {
  MockStandingRepository({this.standing = brightDental});

  final MemberStanding standing;

  static const brightDental = MemberStanding(
    businessName: 'Bright Dental Ltd',
    level: Standing.trusted,
    onTimeMonths: 8,
    paymentsOnTime: 14,
    paymentsDue: 14,
    poolsCompletedOrIn: 3,
    leftWithReplacement: 1,
    poolsLeft: 1,
    problemsRaised: 1,
    problemsUpheld: 1,
    lostChargebacks: 0,
  );

  @override
  Future<MemberStanding> myStanding() async => standing;
}
