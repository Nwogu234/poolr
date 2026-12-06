import 'package:meta/meta.dart';

/// A business in a Connect pool (members only see this list).
@immutable
class ConnectMember {
  const ConnectMember({required this.businessName, this.isStarter = false, this.isYou = false});

  final String businessName;
  final bool isStarter;
  final bool isYou;
}

/// A comment in a Connect pool. Plain text only.
@immutable
class ConnectComment {
  const ConnectComment({required this.id, required this.authorBusiness, required this.body});

  final String id;
  final String authorBusiness;
  final String body;
}

/// A Connect pool: matchmaking for a vendor that isn't on Poolr, from
/// `connect_pool`. No money goes through Poolr.
@immutable
class ConnectPool {
  const ConnectPool({
    required this.id,
    required this.shareSlug,
    required this.vendorName,
    required this.startedBy,
    required this.memberCount,
    required this.inviteAsks,
    required this.isMember,
    this.askedByMe = false,
    this.members = const [],
    this.comments = const [],
  });

  final String id;

  /// The random public link code (C1). Use it in anything shared, never [id].
  final String shareSlug;
  final String vendorName;
  final String startedBy;
  final int memberCount;

  /// Members who have asked Poolr to invite the vendor.
  final int inviteAsks;
  final bool isMember;
  final bool askedByMe;
  final List<ConnectMember> members;
  final List<ConnectComment> comments;
}

/// A pool the business could join now, from `start-pool-search`.
@immutable
class PoolSuggestion {
  const PoolSuggestion({required this.dealId, required this.poolId});

  final String dealId;
  final String poolId;
}

/// Whether a vendor name matches a Poolr vendor (board 10).
@immutable
class VendorLookup {
  const VendorLookup({required this.name, this.dealId});

  final String name;

  /// The vendor's deal when it is on Poolr; null when it isn't.
  final String? dealId;

  bool get onPoolr => dealId != null;
}
