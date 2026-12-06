import 'package:meta/meta.dart';

import 'deal.dart';

/// What the invite page (board 1) shows for a pool link. Comes from the
/// `pool_preview` RPC. Signed out, people are shown only as initials and
/// the inviter's personal name is withheld (security decision C1).
@immutable
class PoolPreview {
  const PoolPreview({
    required this.shareSlug,
    required this.deal,
    required this.poolNumber,
    required this.inviterInitials,
    required this.inviterBusiness,
    required this.memberCount,
    this.inviterName,
    this.inviterFirstName,
    this.inviterTown,
    this.memberInitials = const [],
  });

  final String shareSlug;
  final Deal deal;
  final int poolNumber;

  /// Full name, only when the visitor is signed in.
  final String? inviterName;

  /// First name, shown on the invite page even when signed out (owner
  /// decision, 6 Dec: "Aisha from Bright Dental Ltd", on this page only).
  final String? inviterFirstName;
  final String inviterInitials;
  final String inviterBusiness;
  final String? inviterTown;

  /// Businesses already in, and their initials (names stay hidden signed out).
  final int memberCount;
  final List<String> memberInitials;

  /// Who to name in the copy: the inviter's first name when known, else
  /// their business.
  String get inviterLabel => inviterFirstName ?? inviterName?.split(' ').first ?? inviterBusiness;

  int get seatsNow => memberCount;

  /// Seats still needed to start if you join.
  int get moreAfterYou => (deal.startAt - seatsNow - 1).clamp(0, deal.maxSeats);
}
