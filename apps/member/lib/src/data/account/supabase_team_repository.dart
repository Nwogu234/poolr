import 'dart:async';

import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'account_pages_mapper.dart';

/// Business and team. Reads `businesses`, `countries`, `business_members`,
/// the caller's own `profiles` row and, for owners, `team_invites`; writes
/// with `update_business`, `invite_teammate`, `set_teammate_role` and
/// `remove_teammate`.
///
/// `REAUTH_REQUIRED` passes through as [ReauthRequiredException] so the
/// screen's withReauth can ask "Confirm it's you"; every other refusal
/// becomes a [TeamException] with the contract code.
class SupabaseTeamRepository implements TeamRepository {
  SupabaseTeamRepository(this._api, {required this.userId, required this.businessId, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final PoolrApi _api;
  final String Function() userId;
  final String Function() businessId;
  final DateTime Function() _now;

  /// Ticks after each change made here, so [watch] re-reads.
  // The team tables are not on the realtime allow-list; changes made from
  // another device show on the next open.
  final _changed = StreamController<void>.broadcast();

  /// The team now, then again after every change made here. A failed read
  /// arrives as an error event and the stream stays open.
  @override
  Stream<BusinessTeam> watch() {
    StreamSubscription<void>? changes;
    late final StreamController<BusinessTeam> out;
    Future<void> emit() async {
      try {
        final team = await _load();
        if (!out.isClosed) out.add(team);
      } on Object catch (e, st) {
        if (!out.isClosed) out.addError(e, st);
      }
    }

    out = StreamController<BusinessTeam>(
      onListen: () {
        changes = _changed.stream.listen((_) => emit());
        emit();
      },
      onCancel: () async {
        await changes?.cancel();
        await out.close();
      },
    );
    return out.stream;
  }

  Future<BusinessTeam> _load() async {
    final uid = userId();
    final bid = businessId();
    final (businesses, members, profiles) = await (
      _api.select(
        'businesses',
        columns: const ['id', 'name', 'country_code', 'company_number', 'sector', 'postcode', 'town'],
        eq: {'id': bid},
      ),
      _api.select(
        'business_members',
        columns: const ['user_id', 'role', 'monthly_limit_minor'],
        eq: {'business_id': bid},
      ),
      // Only the caller's own profile is readable (RLS).
      _api.select('profiles', columns: const ['id', 'full_name', 'job_title'], eq: {'id': uid}),
    ).wait;
    final business = businesses.firstOrNull;
    if (business == null) throw const TeamException('NOT_FOUND');
    final youAreOwner = members.any((m) => m['user_id'] == uid && m['role'] == 'owner');
    final (countries, invites) = await (
      _api.select(
        'countries',
        columns: const ['code', 'name', 'currency', 'vat_rate_bps'],
        eq: {'code': business['country_code']},
      ),
      // `team_invites` is readable by the team owner only.
      youAreOwner
          ? _api.select(
              'team_invites',
              columns: const ['id', 'email', 'member_role', 'expires_at', 'accepted_at'],
              eq: {'business_id': bid},
              orderBy: 'expires_at',
            )
          : Future.value(const <Map<String, Object?>>[]),
    ).wait;
    final details = businessDetailsFrom(business, countries.firstOrNull);
    final me = profiles.firstOrNull;
    return BusinessTeam(
      business: details,
      members: [for (final m in members) teamMemberFrom(m, profile: m['user_id'] == uid ? me : null, youId: uid)],
      invites: pendingInvitesFrom(invites, now: _now().toUtc()),
      // CONTRACT GAP: no business-wide monthly limit for team pools (limits
      // are per teammate, `business_members.monthly_limit_minor`). Zero hides
      // the line.
      teamMonthlyLimit: Money(0, details.currency),
    );
  }

  /// Runs [call], turning a contract refusal into a [TeamException].
  /// [ReauthRequiredException] is not a `PoolrRpcException`, so it passes.
  static Future<T> _mapped<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PoolrRpcException catch (e) {
      throw TeamException(e.code);
    }
  }

  /// Runs an RPC, maps refusals and tells [watch] to re-read.
  Future<void> _write(String rpc, Map<String, Object?> params) async {
    await _mapped(() => _api.rpc<Object?>(rpc, params: params));
    _changed.add(null);
  }

  /// `update_business` with `p_name`. The backend refuses names with web or
  /// email addresses (`INVALID_INPUT`, "Names can't contain web or email
  /// addresses."); an empty name is refused here the same way.
  @override
  Future<void> renameBusiness(String name) async {
    final n = name.trim();
    if (n.isEmpty) throw const TeamException(TeamException.invalidInput);
    await _write('update_business', {'p_business_id': businessId(), 'p_name': n});
  }

  /// `invite_teammate` (owner only; Can join pools or Invoices only).
  @override
  Future<void> invite(String email, TeamRole role) async {
    if (role == TeamRole.owner) throw const TeamException(TeamException.invalidInput);
    await _write('invite_teammate', {'p_business_id': businessId(), 'p_email': email.trim(), 'p_role': role.wire});
  }

  /// `set_teammate_role`. The RPC sets `monthly_limit_minor` to whatever is
  /// sent (null clears it), so the teammate's current limit is read first and
  /// sent back unchanged.
  @override
  Future<void> changeRole(String userId, TeamRole role) async {
    if (role == TeamRole.owner) throw const TeamException(TeamException.invalidInput);
    final bid = businessId();
    final rows = await _mapped(
      () => _api.select(
        'business_members',
        columns: const ['user_id', 'monthly_limit_minor'],
        eq: {'business_id': bid, 'user_id': userId},
      ),
    );
    final limit = rows.firstOrNull?['monthly_limit_minor'];
    await _write('set_teammate_role', {
      'p_business_id': bid,
      'p_user_id': userId,
      'p_role': role.wire,
      if (limit is num) 'p_monthly_limit_minor': limit.toInt(),
    });
  }

  /// `remove_teammate`.
  @override
  Future<void> remove(String userId) => _write('remove_teammate', {'p_business_id': businessId(), 'p_user_id': userId});
}
