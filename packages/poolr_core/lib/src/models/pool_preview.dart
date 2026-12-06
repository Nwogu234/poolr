import 'package:meta/meta.dart';

import 'deal.dart';
import 'pool.dart';

/// What the invite page (board 1) shows for a pool link, signed out.
/// Comes from the `pool_preview` RPC.
@immutable
class PoolPreview {
  const PoolPreview({
    required this.shareSlug,
    required this.deal,
    required this.poolNumber,
    required this.inviterName,
    required this.inviterBusiness,
    required this.members,
    this.inviterTown,
  });

  final String shareSlug;
  final Deal deal;
  final int poolNumber;
  final String inviterName;
  final String inviterBusiness;
  final String? inviterTown;

  /// Businesses already in (names only).
  final List<PoolMember> members;

  String get inviterFirstName => inviterName.split(' ').first;

  String get inviterInitials {
    final parts = inviterName.split(' ').where((p) => p.isNotEmpty).toList();
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  int get seatsNow => members.length;

  /// Seats still needed to start if you join.
  int get moreAfterYou => (deal.startAt - seatsNow - 1).clamp(0, deal.maxSeats);
}
