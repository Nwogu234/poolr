import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../../data/backend.dart';

/// Pools, members and comments from the backend, shared by V4 (Pools and
/// members, on a computer) and M3 (Reply in a pool, on a phone). The rows
/// here follow the contract; each screen turns them into its own view
/// models (pools_data.dart, pool_phone_data.dart).
///
/// Reads: `vendor_pools`, `pool_members`, `pool_comments`.
/// Writes: `vendor_post_comment`, `pin_comment`, `confirm_setup`,
/// `request_member_removal`.
class PoolsRepository {
  const PoolsRepository(this._api);

  final PoolrApi _api;

  Future<VendorPoolsPayload> pools(String vendorId, {String? productId}) async {
    final json = await _api.rpc<Object?>('vendor_pools', params: {'p_vendor_id': vendorId, 'p_product_id': ?productId});
    return VendorPoolsPayload.fromJson(_map(json));
  }

  Future<List<PoolMemberRow>> members(String poolId) async {
    final json = await _api.rpc<Object?>('pool_members', params: {'p_pool_id': poolId});
    return [for (final r in _list(json)) PoolMemberRow.fromJson(_map(r))];
  }

  Future<PoolCommentsPayload> comments(String poolId) async {
    final json = await _api.rpc<Object?>('pool_comments', params: {'p_pool_id': poolId});
    return PoolCommentsPayload.fromJson(_map(json));
  }

  /// Posts the vendor's reply, answering [parentId] when it is a question.
  /// Throws `COMMENT_HAS_PAYMENT_DETAILS` for card or bank details.
  Future<void> postComment({required String poolId, required String body, String? parentId}) =>
      _api.rpc<Object?>('vendor_post_comment', params: {'p_pool_id': poolId, 'p_body': body, 'p_parent_id': ?parentId});

  /// Pins or unpins one of the vendor's own comments.
  Future<void> pinComment(String commentId, {required bool pinned}) =>
      _api.rpc<Object?>('pin_comment', params: {'p_comment_id': commentId, 'p_pinned': pinned});

  /// The vendor says this business is set up.
  Future<void> confirmSetup(String seatId) => _api.rpc<Object?>('confirm_setup', params: {'p_seat_id': seatId});

  /// Asks Poolr to remove a member (owner only). Returns the dispute id.
  Future<String?> requestMemberRemoval({required String seatId, required String reason}) async {
    final json = await _api.rpc<Object?>('request_member_removal', params: {'p_seat_id': seatId, 'p_reason': reason});
    return json is Map ? json['dispute_id'] as String? : null;
  }
}

final poolsRepositoryProvider = Provider<PoolsRepository>((ref) => PoolsRepository(ref.watch(poolrApiProvider)));

/// `vendor_pools(p_vendor_id)` for the vendor the portal is showing.
final vendorPoolsProvider = FutureProvider<VendorPoolsPayload>((ref) {
  final vendorId = ref.watch(currentVendorProvider.select((v) => v?.vendorId));
  if (vendorId == null) throw const PoolrRpcException('NOT_ALLOWED');
  return ref.watch(poolsRepositoryProvider).pools(vendorId);
});

/// `pool_members(p_pool_id)`. Watches the signed-in person, so signing out
/// drops every pool's members.
final poolMembersProvider = FutureProvider.family<List<PoolMemberRow>, String>((ref, poolId) {
  ref.watch(signedInUserIdProvider);
  return ref.watch(poolsRepositoryProvider).members(poolId);
});

/// `pool_comments(p_pool_id)`. Refetched after the vendor posts or pins.
/// Watches the signed-in person, so signing out drops every thread.
// TODO(realtime): subscribe to `pool:{pool_id}` and refetch on its events.
final poolCommentsProvider = FutureProvider.family<PoolCommentsPayload, String>((ref, poolId) {
  ref.watch(signedInUserIdProvider);
  return ref.watch(poolsRepositoryProvider).comments(poolId);
});

// ---------------------------------------------------------------------------
// Contract rows
// ---------------------------------------------------------------------------

class VendorPoolsPayload {
  const VendorPoolsPayload({required this.products, required this.pools});

  factory VendorPoolsPayload.fromJson(Map<String, dynamic> j) => VendorPoolsPayload(
    products: [for (final r in _list(j['products'])) ProductRow.fromJson(_map(r))],
    pools: [for (final r in _list(j['pools'])) PoolRow.fromJson(_map(r))],
  );

  final List<ProductRow> products;

  /// Forming and live pools, in the backend's order.
  final List<PoolRow> pools;

  PoolRow? pool(String id) {
    for (final p in pools) {
      if (p.id == id) return p;
    }
    return null;
  }

  ProductRow? product(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }
}

/// `vendor_pools().products[]`.
class ProductRow {
  const ProductRow({required this.id, required this.name, required this.businesses, this.status});

  factory ProductRow.fromJson(Map<String, dynamic> j) => ProductRow(
    id: j['product_id'] as String,
    name: (j['name'] as String?) ?? '',
    status: j['status'] as String?,
    businesses: _int(j['businesses']) ?? 0,
  );

  final String id;
  final String name;
  final String? status;

  /// Businesses with an open seat (pledged, active or notice).
  final int businesses;
}

/// `vendor_pools().pools[]`.
class PoolRow {
  const PoolRow({
    required this.id,
    required this.productId,
    required this.number,
    required this.label,
    required this.status,
    required this.seatsNow,
    required this.maxSeats,
    this.seatsToStart,
    this.priceNowMinor,
    required this.currency,
    this.startedAt,
    this.needsReply = false,
    this.renewsAt,
    this.nextTierSeats,
    this.nextTierPriceMinor,
    this.seatOpeningAt,
  });

  factory PoolRow.fromJson(Map<String, dynamic> j) {
    final next = j['next_tier'];
    return PoolRow(
      id: j['pool_id'] as String,
      productId: j['product_id'] as String,
      number: _int(j['number']) ?? 0,
      label: (j['label'] as String?) ?? '',
      status: (j['status'] as String?) ?? '',
      seatsNow: _int(j['seats_now']) ?? 0,
      maxSeats: _int(j['max_seats']) ?? 5,
      seatsToStart: _int(j['seats_to_start']),
      priceNowMinor: _int(j['price_now_minor']),
      currency: (j['currency'] as String?) ?? 'GBP',
      startedAt: _date(j['started_at']),
      needsReply: j['needs_reply'] == true,
      renewsAt: _date(j['renews_at']),
      nextTierSeats: next is Map ? _int(next['seats']) : null,
      nextTierPriceMinor: next is Map ? _int(next['price_minor']) : null,
      seatOpeningAt: _date(j['seat_opening_at']),
    );
  }

  final String id;
  final String productId;
  final int number;

  /// "Pool 7 · Leeds" (the first business's town, when there is one).
  final String label;

  /// forming or live.
  final String status;
  final int seatsNow;
  final int maxSeats;
  final int? seatsToStart;
  final int? priceNowMinor;
  final String currency;
  final DateTime? startedAt;
  final bool needsReply;
  final DateTime? renewsAt;
  final int? nextTierSeats;
  final int? nextTierPriceMinor;

  /// When the first member giving notice leaves.
  final DateTime? seatOpeningAt;

  bool get forming => status == 'forming';
}

/// `pool_members()[]`, with the set-up dates the vendor's team sees.
class PoolMemberRow {
  const PoolMemberRow({
    required this.seatId,
    required this.businessName,
    required this.status,
    this.joinedAt,
    this.startedAt,
    this.setupDueAt,
    this.setupConfirmedAt,
    this.receivedAt,
  });

  factory PoolMemberRow.fromJson(Map<String, dynamic> j) => PoolMemberRow(
    seatId: j['seat_id'] as String,
    businessName: (j['business_name'] as String?) ?? '',
    status: (j['status'] as String?) ?? '',
    joinedAt: _date(j['joined_at']),
    startedAt: _date(j['started_at']),
    setupDueAt: _date(j['setup_due_at']),
    setupConfirmedAt: _date(j['setup_confirmed_at']),
    receivedAt: _date(j['received_at']),
  );

  final String seatId;
  final String businessName;

  /// pledged, active or notice.
  final String status;
  final DateTime? joinedAt;
  final DateTime? startedAt;
  final DateTime? setupDueAt;
  final DateTime? setupConfirmedAt;

  /// When the member said the set-up was done.
  final DateTime? receivedAt;

  /// Set-up still waiting on the vendor: started, not confirmed by either side.
  bool get setupWaiting =>
      (status == 'active' || status == 'notice') &&
      setupDueAt != null &&
      setupConfirmedAt == null &&
      receivedAt == null;
}

/// `pool_comments()`: comments come newest first and are kept here oldest
/// first, the order both screens show them in.
class PoolCommentsPayload {
  const PoolCommentsPayload({this.vendorReplyHours, required this.comments});

  factory PoolCommentsPayload.fromJson(Map<String, dynamic> j) => PoolCommentsPayload(
    vendorReplyHours: (j['vendor_reply_hours'] as num?)?.toDouble(),
    comments: [for (final r in _list(j['comments'])) PoolCommentRow.fromJson(_map(r))].reversed.toList(),
  );

  final double? vendorReplyHours;

  /// Oldest first.
  final List<PoolCommentRow> comments;

  /// The question waiting longest for an answer: a reply from the box
  /// answers it.
  String? get openQuestionId {
    for (final c in comments) {
      if (c.isQuestion && c.answeredAt == null && !c.deleted) return c.id;
    }
    return null;
  }
}

/// `pool_comments().comments[]`.
class PoolCommentRow {
  const PoolCommentRow({
    required this.id,
    this.parentId,
    required this.body,
    required this.createdAt,
    this.isQuestion = false,
    this.answeredAt,
    this.pinned = false,
    this.isVendor = false,
    this.isPoolr = false,
    this.deleted = false,
    this.authorFirstName,
    this.authorBusinessName,
  });

  factory PoolCommentRow.fromJson(Map<String, dynamic> j) => PoolCommentRow(
    id: j['id'] as String,
    parentId: j['parent_id'] as String?,
    body: (j['body'] as String?) ?? '',
    createdAt: _date(j['created_at']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    isQuestion: j['is_question'] == true,
    answeredAt: _date(j['answered_at']),
    pinned: j['pinned'] == true,
    isVendor: j['is_vendor'] == true,
    isPoolr: j['is_poolr'] == true,
    deleted: j['deleted'] == true,
    authorFirstName: j['author_first_name'] as String?,
    authorBusinessName: j['author_business_name'] as String?,
  );

  final String id;
  final String? parentId;

  /// Written by a person: always shown as plain text.
  final String body;
  final DateTime createdAt;
  final bool isQuestion;
  final DateTime? answeredAt;
  final bool pinned;
  final bool isVendor;
  final bool isPoolr;
  final bool deleted;
  final String? authorFirstName;
  final String? authorBusinessName;

  /// "Poolr", the vendor's trading name, or the member's business.
  String get authorName => isPoolr ? 'Poolr' : (authorBusinessName ?? authorFirstName ?? '');

  /// The vendor pins and unpins its own comments only, never Poolr notices.
  bool get canPin => isVendor && !isPoolr && !deleted;
}

Map<String, dynamic> _map(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};
List<Object?> _list(Object? v) => v is List ? v.cast<Object?>() : const [];
int? _int(Object? v) => v is num ? v.toInt() : null;
DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
