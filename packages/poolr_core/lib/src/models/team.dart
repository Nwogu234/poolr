import 'package:meta/meta.dart';

import 'money.dart';

/// `business_members.role`: Owner (everything), Can join pools (up to a
/// monthly limit) or Invoices only (e.g. the accountant).
enum TeamRole {
  owner('owner'),
  canJoin('can_join'),
  invoicesOnly('invoices_only');

  const TeamRole(this.wire);

  /// The value the backend uses.
  final String wire;
}

/// The business as shown on "Business and team" (`businesses` plus
/// `countries`).
@immutable
class BusinessDetails {
  const BusinessDetails({
    required this.id,
    required this.name,
    required this.companyNumber,
    required this.address,
    required this.sector,
    required this.staff,
    required this.countryName,
    required this.currency,
    required this.vatRateBps,
    required this.shownToMembersAs,
  });

  final String id;
  final String name;

  /// Companies House number.
  final String companyNumber;

  /// Registered address from Companies House, on one line.
  final String address;
  final String sector;

  /// Number of staff.
  final int staff;
  final String countryName;
  final String currency;

  /// `countries.vat_rate_bps`: 2000 is 20%.
  final int vatRateBps;

  /// The name other members see.
  final String shownToMembersAs;

  BusinessDetails copyWith({String? name, String? shownToMembersAs}) => BusinessDetails(
    id: id,
    name: name ?? this.name,
    companyNumber: companyNumber,
    address: address,
    sector: sector,
    staff: staff,
    countryName: countryName,
    currency: currency,
    vatRateBps: vatRateBps,
    shownToMembersAs: shownToMembersAs ?? this.shownToMembersAs,
  );
}

/// A person on the business's team (`business_members` with their profile).
@immutable
class TeamMember {
  const TeamMember({
    required this.userId,
    required this.fullName,
    required this.role,
    this.jobTitle,
    this.isYou = false,
  });

  final String userId;
  final String fullName;
  final String? jobTitle;
  final TeamRole role;
  final bool isYou;

  /// "AO" for Aisha Okafor.
  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  TeamMember copyWith({TeamRole? role}) =>
      TeamMember(userId: userId, fullName: fullName, jobTitle: jobTitle, role: role ?? this.role, isYou: isYou);
}

/// An invite not yet accepted (`team_invites`).
@immutable
class TeamInvite {
  const TeamInvite({required this.id, required this.email, required this.role});

  final String id;
  final String email;
  final TeamRole role;
}

/// Everything on "Business and team".
@immutable
class BusinessTeam {
  const BusinessTeam({
    required this.business,
    required this.members,
    required this.invites,
    required this.teamMonthlyLimit,
  });

  final BusinessDetails business;
  final List<TeamMember> members;
  final List<TeamInvite> invites;

  /// Monthly limit for team pools.
  final Money teamMonthlyLimit;

  /// True when the signed-in person is an owner and can manage the team.
  bool get youAreOwner => members.any((m) => m.isYou && m.role == TeamRole.owner);
}
