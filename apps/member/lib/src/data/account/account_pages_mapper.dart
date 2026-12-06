import 'package:poolr_core/poolr_core.dart';

/// Pure JSON -> model mapping for the account area (Account hub, Business
/// and team, Privacy, Standing). Rows come from `PoolrApi.select` or RPC
/// results shaped as in docs/contract.

/// `profiles.standing` (member/trusted/long_standing). Unknown or missing
/// values fall back to the entry level.
Standing standingFrom(Object? wire) => switch (wire) {
  'trusted' => Standing.trusted,
  'long_standing' => Standing.longStanding,
  _ => Standing.member,
};

/// `business_members.role` for the Account hub.
MemberRole memberRoleFrom(Object? wire) => switch (wire) {
  'owner' => MemberRole.owner,
  'invoices_only' => MemberRole.invoicesOnly,
  _ => MemberRole.canJoin,
};

/// `business_members.role` / `team_invites.member_role` for Business and team.
TeamRole teamRoleFrom(Object? wire) => switch (wire) {
  'owner' => TeamRole.owner,
  'invoices_only' => TeamRole.invoicesOnly,
  _ => TeamRole.canJoin,
};

/// An ISO 8601 UTC time, or null.
DateTime? timeFrom(Object? iso) => iso is String ? DateTime.tryParse(iso)?.toUtc() : null;

int _int(Object? v) => switch (v) {
  final int i => i,
  final num n => n.toInt(),
  final String s => int.tryParse(s) ?? 0,
  _ => 0,
};

String _text(Object? v) => v is String ? v.trim() : '';

/// `my_pools_summary.next_payment` as (amount, due date); both null when
/// nothing is scheduled.
(Money?, DateTime?) nextPaymentFrom(Map<String, Object?> summary) {
  final next = summary['next_payment'];
  final currency = summary['currency'];
  if (next is! Map || currency is! String) return (null, null);
  final amount = next['amount_minor'];
  final due = timeFrom(next['due_at']);
  if (amount is! num || due == null) return (null, null);
  return (Money(amount.toInt(), currency), due);
}

/// Statuses of a case still in progress (`disputes.status`).
const openDisputeStatuses = {'open', 'vendor_replied', 'escalated'};

/// How many of the business's `disputes` rows are still open.
int openDisputeCount(List<Map<String, Object?>> rows) =>
    rows.where((r) => openDisputeStatuses.contains(r['status'])).length;

/// "Leeds LS1 5HD" from `businesses.town` and `postcode`.
// CONTRACT GAP: the registered address (street lines) is not in `businesses`;
// the screen shows town and postcode, and hides the line when both are empty.
String addressFrom(Map<String, Object?> business) =>
    [_text(business['town']), _text(business['postcode'])].where((p) => p.isNotEmpty).join(' ');

/// `businesses` + `countries` rows as shown on Business and team.
BusinessDetails businessDetailsFrom(Map<String, Object?> business, Map<String, Object?>? country) {
  final name = _text(business['name']);
  return BusinessDetails(
    id: business['id']! as String,
    name: name,
    companyNumber: _text(business['company_number']),
    address: addressFrom(business),
    sector: _text(business['sector']),
    // CONTRACT GAP: no staff count; `size_band` is a band, not a number.
    // 0 makes the screen show the sector alone.
    staff: 0,
    countryName: _text(country?['name']).isEmpty ? _text(business['country_code']) : _text(country?['name']),
    currency: _text(country?['currency']),
    // `vat_rate_bps` is null where Stripe Tax decides (US).
    vatRateBps: _int(country?['vat_rate_bps']),
    // CONTRACT GAP: "show initials" is not stored, so members see the name.
    shownToMembersAs: name,
  );
}

/// A `business_members` row with the person's `profiles` row when the
/// caller may read it (only their own, under RLS).
// CONTRACT GAP: teammates' names and job titles (no business_team() read);
// other people's rows come with an empty name and the screen shows the role.
TeamMember teamMemberFrom(Map<String, Object?> member, {Map<String, Object?>? profile, required String youId}) {
  final userId = member['user_id']! as String;
  final jobTitle = _text(profile?['job_title']);
  return TeamMember(
    userId: userId,
    fullName: _text(profile?['full_name']),
    jobTitle: jobTitle.isEmpty ? null : jobTitle,
    role: teamRoleFrom(member['role']),
    isYou: userId == youId,
  );
}

/// Pending `team_invites` (not accepted, not expired), oldest first as read.
List<TeamInvite> pendingInvitesFrom(List<Map<String, Object?>> rows, {required DateTime now}) => [
  for (final r in rows)
    if (r['accepted_at'] == null && (timeFrom(r['expires_at'])?.isAfter(now) ?? false))
      TeamInvite(id: r['id']! as String, email: _text(r['email']), role: teamRoleFrom(r['member_role'])),
];

/// `export-data`'s `{download_url, expires_at}` as the link to open. Throws
/// [FormatException] when the link is missing or not absolute; the screen
/// still checks https and the host before opening it.
Uri exportLinkFrom(Object? body) {
  final url = body is Map ? body['download_url'] : null;
  final uri = url is String ? Uri.tryParse(url) : null;
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
    throw const FormatException('export-data returned no download link');
  }
  return uri;
}
