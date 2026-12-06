import 'package:meta/meta.dart';

import 'deal.dart';

/// `pools.status`. A pool that reaches its maximum stays `live`; a
/// joiner then starts the next numbered pool.
enum PoolStatus { forming, live, ended, closed, merged }

/// `profiles.standing`.
enum Standing { member, trusted, longStanding }

/// A business in a pool, as other members see it: business name only.
@immutable
class PoolMember {
  const PoolMember({
    required this.businessName,
    required this.joinedAt,
    this.isYou = false,
    this.startedPool = false,
    this.standing = Standing.member,
  });

  final String businessName;
  final DateTime joinedAt;
  final bool isYou;
  final bool startedPool;
  final Standing standing;

  String get initials {
    final words = businessName.split(RegExp(r'\s+')).where((w) => w.isNotEmpty && w != 'Ltd' && w != '&').toList();
    if (words.isEmpty) return '?';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return (words[0][0] + words[1][0]).toUpperCase();
  }
}

/// One numbered pool for a deal (a deal can have many pools of up to 5).
@immutable
class Pool {
  const Pool({
    required this.id,
    required this.deal,
    required this.number,
    required this.status,
    required this.members,
    required this.startedBy,
  });

  final String id;
  final Deal deal;

  /// "Pool 4".
  final int number;
  final PoolStatus status;
  final List<PoolMember> members;

  /// "Aisha Okafor, Bright Dental".
  final String startedBy;

  int get joined => members.length;
  int get toStart => (deal.startAt - joined).clamp(0, deal.maxSeats);
  int get openSeats => deal.maxSeats - joined;
  bool get isFull => joined >= deal.maxSeats;
}
