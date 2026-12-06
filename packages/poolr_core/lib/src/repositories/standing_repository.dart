import '../models/standing.dart';

/// The signed-in member's standing (board "Your standing"). Read only; the
/// daily `standing` job updates it.
abstract interface class StandingRepository {
  Future<MemberStanding> myStanding();
}
