import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'account_pages_mapper.dart';

/// The Account hub's row details, put together from the reads the contract
/// has: `business_members.role` (+ team size), `businesses.verified_at`,
/// `profiles.standing`, `my_pools_summary.next_payment` and the business's
/// `disputes`.
// CONTRACT GAP: one account-summary read (role, verified, standing, team
// size, payments on time n of m, next charge, open disputes + stage).
class SupabaseAccountSummaryRepository implements AccountSummaryRepository {
  SupabaseAccountSummaryRepository(this._api, {required this.userId, required this.businessId});

  final PoolrApi _api;
  final String Function() userId;
  final String Function() businessId;

  @override
  Future<AccountSummary> summary() async {
    final uid = userId();
    final bid = businessId();
    final (members, businesses, profiles, pools, disputes) = await (
      _api.select('business_members', columns: const ['user_id', 'role'], eq: {'business_id': bid}),
      _api.select('businesses', columns: const ['id', 'verified_at'], eq: {'id': bid}),
      _api.select('profiles', columns: const ['id', 'standing'], eq: {'id': uid}),
      _api.rpc<Map<String, Object?>>('my_pools_summary', params: {'p_business_id': bid}),
      // Invoices-only teammates can't read disputes (RLS): the count is 0.
      _api.select('disputes', columns: const ['id', 'status'], eq: {'business_id': bid}),
    ).wait;
    final me = members.where((m) => m['user_id'] == uid).firstOrNull;
    final (nextPayment, nextPaymentAt) = nextPaymentFrom(pools);
    return AccountSummary(
      role: memberRoleFrom(me?['role']),
      businessVerified: businesses.firstOrNull?['verified_at'] != null,
      standing: standingFrom(profiles.firstOrNull?['standing']),
      // CONTRACT GAP: payments on time (n of m) has no read; 0 of 0 hides
      // the line on the hub.
      paymentsOnTime: 0,
      paymentsDue: 0,
      nextPayment: nextPayment,
      nextPaymentAt: nextPaymentAt,
      openDisputes: openDisputeCount(disputes),
      teamSize: members.length,
      // A passkey on this phone is device-local, not a server fact. No
      // passkey enrolment exists yet (contract gap), so it is off.
      passkeyOnThisDevice: false,
    );
  }
}
