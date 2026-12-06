import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'account_pages_mapper.dart';

/// "Your standing": the level from `profiles.standing` and the business name
/// from `businesses`.
// CONTRACT GAP: my_standing() (payments on time/due, pools completed or in,
// left with replacement, problems raised/upheld, lost chargebacks, months in
// a row). Until it exists the counts are unknown: detailsKnown is false and
// the screen hides the progress and the "based on" rows.
class SupabaseStandingRepository implements StandingRepository {
  SupabaseStandingRepository(this._api, {required this.userId, required this.businessId});

  final PoolrApi _api;
  final String Function() userId;
  final String Function() businessId;

  @override
  Future<MemberStanding> myStanding() async {
    final (profiles, businesses) = await (
      _api.select('profiles', columns: const ['id', 'standing'], eq: {'id': userId()}),
      _api.select('businesses', columns: const ['id', 'name'], eq: {'id': businessId()}),
    ).wait;
    final name = businesses.firstOrNull?['name'];
    return MemberStanding(
      businessName: name is String ? name : '',
      level: standingFrom(profiles.firstOrNull?['standing']),
      onTimeMonths: 0,
      paymentsOnTime: 0,
      paymentsDue: 0,
      poolsCompletedOrIn: 0,
      leftWithReplacement: 0,
      poolsLeft: 0,
      problemsRaised: 0,
      problemsUpheld: 0,
      lostChargebacks: 0,
      detailsKnown: false,
    );
  }
}
