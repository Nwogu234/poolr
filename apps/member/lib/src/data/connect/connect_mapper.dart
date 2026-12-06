import 'package:poolr_core/poolr_core.dart';

/// JSON from docs/contract/api-contract.md "Connect pools" and
/// `start-pool-search` -> poolr_core models. Pure functions.

/// `connect_pool` -> [ConnectPool].
///
/// [id] is the pool asked for (the answer's `connect_pool_id` wins when
/// present). [shareSlug] is the slug the app already knows (from
/// `start_connect_pool` or the link it was opened with).
ConnectPool connectPoolFromJson(Map<String, Object?> json, {required String id, String? shareSlug}) {
  final isMember = json['is_member'] == true;
  final members = json['members'];
  final comments = json['comments'];
  return ConnectPool(
    id: _str(json['connect_pool_id']) ?? id,
    // CONTRACT GAP: `connect_pool` does not return `share_slug`; only
    // `start_connect_pool` does. Read it when the backend adds it, else use
    // the slug we know; never fall back to the id (C1).
    shareSlug: _str(json['share_slug']) ?? shareSlug ?? '',
    vendorName: _str(json['vendor_name']) ?? '',
    // Initials for visitors, the business name for members (backend decides).
    startedBy: _str(json['started_by']) ?? '',
    memberCount: _int(json['member_count']),
    inviteAsks: _int(json['invite_asks']),
    isMember: isMember,
    askedByMe: json['asked_by_me'] == true,
    // Members and comments are for members only, whatever the answer holds.
    members: isMember && members is List
        ? [for (final m in members.whereType<Map<String, Object?>>()) connectMemberFromJson(m)]
        : const [],
    comments: isMember && comments is List
        ? [for (final c in comments.whereType<Map<String, Object?>>()) connectCommentFromJson(c)]
        : const [],
  );
}

/// `connect_pool.members[]`: business name, is_starter, joined_at.
ConnectMember connectMemberFromJson(Map<String, Object?> json) => ConnectMember(
  businessName: _str(json['business_name']) ?? '',
  isStarter: json['is_starter'] == true,
  // CONTRACT GAP: members[] has no `is_mine`, so "(you)" can't be shown.
  isYou: json['is_mine'] == true,
);

/// `connect_pool.comments[]`. Plain text only.
ConnectComment connectCommentFromJson(Map<String, Object?> json) => ConnectComment(
  id: _str(json['id']) ?? '',
  authorBusiness: _str(json['author_business_name']) ?? '',
  body: _str(json['body']) ?? '',
);

/// `start-pool-search` `vendors_on_poolr[]` -> pools to join now.
///
/// CONTRACT GAP: the items' fields aren't in the contract. Reads
/// `product_id` (the deal, as in `deals_v`) and `forming_pool_id` (or
/// `deal_id` / `pool_id`); items without a deal are skipped.
List<PoolSuggestion> poolSuggestionsFromJson(Map<String, Object?> json) {
  final vendors = json['vendors_on_poolr'];
  if (vendors is! List) return const [];
  return [
    for (final v in vendors.whereType<Map<String, Object?>>())
      if (_str(v['product_id']) ?? _str(v['deal_id']) case final dealId?)
        PoolSuggestion(dealId: dealId, poolId: _str(v['forming_pool_id']) ?? _str(v['pool_id']) ?? ''),
  ];
}

/// How many vendors a `start-pool-search` answer found, for `record_search`.
int searchResultCount(Map<String, Object?> json) => switch (json['vendors_on_poolr']) {
  final List<Object?> l => l.length,
  _ => 0,
};

/// Same rule as the backend's `private.vendor_key`: lower case, company
/// suffixes dropped, punctuation folded to single spaces.
String vendorKey(String name) => name
    .toLowerCase()
    .replaceAll(RegExp(r'\b(ltd|limited|inc|llc|plc|co)\b\.?'), '')
    .replaceAll(RegExp('[^a-z0-9]+'), ' ')
    .trim();

String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;

int _int(Object? v) => switch (v) {
  final int i => i,
  final num n => n.toInt(),
  final String s => int.tryParse(s) ?? 0,
  _ => 0,
};
