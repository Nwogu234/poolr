import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/admin_api.dart';
import '../../providers.dart';

/// What kind of post it is (`resource_posts.kind`). The label is the pill
/// on the post card.
enum ResourceKind {
  freebie('freebie', 'Freebie'),
  newVendor('new_vendor', 'New vendor'),
  guide('guide', 'Guide'),
  memberGuide('member_guide', 'Member guide'),
  event('event', 'Event'),
  sponsored('sponsored', 'Sponsored');

  const ResourceKind(this.wire, this.label);

  /// The contract's value.
  final String wire;
  final String label;

  static ResourceKind fromWire(String? value) =>
      values.firstWhere((k) => k.wire == value, orElse: () => ResourceKind.guide);
}

/// What staff do with a post (`review_resource_post` p_action).
enum ModerationAction {
  publish('publish'),
  question('question'),
  reject('reject');

  const ModerationAction(this.wire);

  final String wire;

  /// The contract needs a note for question and reject.
  bool get needsNote => this != ModerationAction.publish;
}

/// Claude's check on a post (`ai_check {notes, suggestion}`). Untrusted text.
class AiCheck {
  const AiCheck({required this.notes, this.suggestion});

  factory AiCheck.fromJson(Map<String, Object?> json) =>
      AiCheck(notes: json['notes'] as String? ?? '', suggestion: json['suggestion'] as String?);

  final String notes;

  /// What Claude suggests doing (e.g. publish/question/reject).
  final String? suggestion;
}

/// One post waiting for a person to check it (board A6), from
/// `resource_review_queue`. Title, body and Claude's check are untrusted
/// text: shown as plain text only.
class ResourcePost {
  const ResourcePost({
    required this.id,
    required this.kind,
    required this.authorName,
    required this.country,
    required this.title,
    required this.body,
    this.status = 'pending',
    this.vendorId,
    this.businessId,
    this.createdAt,
    this.aiCheck,
    this.sponsorPriceMinor,
    this.currency = 'GBP',
    this.sponsorWeeks,
  });

  factory ResourcePost.fromJson(Map<String, Object?> json) {
    final ai = json['ai_check'];
    final created = json['created_at'] as String?;
    return ResourcePost(
      id: json['id'] as String,
      kind: ResourceKind.fromWire(json['kind'] as String?),
      authorName: json['author_name'] as String? ?? '',
      country: switch (json['country_code']) {
        final String c => displayCountryCode(c),
        _ => null,
      },
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      status: json['status'] as String? ?? 'pending',
      vendorId: json['vendor_id'] as String?,
      businessId: json['business_id'] as String?,
      createdAt: created == null ? null : DateTime.parse(created).toLocal(),
      aiCheck: ai is Map ? AiCheck.fromJson(ai.asMap) : null,
      // Contract gap: the queue does not return the sponsored price or
      // length yet; only the fixtures fill these.
      sponsorPriceMinor: (json['fixture_sponsor_price_minor'] as num?)?.toInt(),
      currency: json['fixture_sponsor_currency'] as String? ?? 'GBP',
      sponsorWeeks: (json['fixture_sponsor_weeks'] as num?)?.toInt(),
    );
  }

  final String id;
  final ResourceKind kind;

  /// `author_name`: the vendor or member business that posted it.
  final String authorName;

  /// `country_code`, e.g. 'UK'; null = all countries.
  final String? country;
  final String title;
  final String body;
  final String status;

  /// Set when a vendor posted it; staff can ask that vendor a question.
  final String? vendorId;

  /// Set when a member business posted it.
  final String? businessId;
  final DateTime? createdAt;
  final AiCheck? aiCheck;

  /// What the vendor pays for a sponsored post, and for how long (fixture only).
  final int? sponsorPriceMinor;
  final String currency;
  final int? sponsorWeeks;

  /// The vendor to ask a question, or null when no vendor posted it.
  String? get vendorName => vendorId == null ? null : authorName;

  /// Who posted it, as the meta line shows it ("Ledgerly", "Member: Cut & Co").
  String get from => businessId != null && vendorId == null ? 'Member: $authorName' : authorName;

  /// "Submitted 2 Dec", as the board shows it.
  String? get submitted => createdAt == null ? null : 'Submitted ${createdAt!.day} ${_months[createdAt!.month - 1]}';

  /// Claude's check as the card shows it, starting "Claude:".
  String? get aiCheckText => aiCheck == null || aiCheck!.notes.isEmpty ? null : 'Claude: ${aiCheck!.notes}';

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
}

/// "This month" figures beside the posts, from `resources_stats`.
class ResourcesStats {
  const ResourcesStats({required this.postsPublished, required this.waiting, this.sponsoredRevenueMinor});

  factory ResourcesStats.fromJson(Map<String, Object?> json) => ResourcesStats(
    postsPublished: (json['posts_published'] as num?)?.toInt() ?? 0,
    waiting: (json['waiting'] as num?)?.toInt() ?? 0,
    sponsoredRevenueMinor: (json['sponsored_revenue_minor'] as num?)?.toInt(),
  );

  final int postsPublished;
  final int waiting;

  /// null until the backend counts it (the contract returns null for now).
  final int? sponsoredRevenueMinor;
}

/// The feed rules shown on A6.
const feedRules = [
  'Sponsored only from vetted vendors.',
  'Always labelled "Sponsored".',
  'At most 1 in 6 posts sponsored.',
  'Paying never changes a grade.',
];

/// Reads and writes for A6, through the admin API only.
class ResourcesRepository {
  const ResourcesRepository(this._api);

  final AdminApi _api;

  /// `resource_review_queue(p_status?, p_limit?)`.
  Future<List<ResourcePost>> reviewQueue({String status = 'pending', int? limit}) async {
    final res = await _api.rpc('resource_review_queue', {'p_status': status, 'p_limit': ?limit});
    return res.asMapList.map(ResourcePost.fromJson).toList();
  }

  /// `resources_stats(p_country_code?)`.
  Future<ResourcesStats> stats({String? countryCode}) async {
    final res = await _api.rpc('resources_stats', {'p_country_code': countryCode});
    return ResourcesStats.fromJson(res.asMap);
  }

  /// `review_resource_post(p_post_id, p_action, p_note)`; returns the new `status`.
  Future<String?> review(String postId, ModerationAction action, {String? note}) async {
    final res = await _api.rpc('review_resource_post', {'p_post_id': postId, 'p_action': action.wire, 'p_note': note});
    return res.asMap['status'] as String?;
  }
}

final resourcesRepositoryProvider = Provider<ResourcesRepository>(
  (ref) => ResourcesRepository(ref.watch(adminApiProvider)),
);

/// Posts waiting for a check. The queue is not filtered by country on the
/// server, so the screen filters by `country_code`.
final resourcePostsProvider = FutureProvider<List<ResourcePost>>((ref) {
  ref.watch(signedInIdProvider);
  return ref.watch(resourcesRepositoryProvider).reviewQueue();
});

/// "This month" figures for the chosen country (null = all).
final resourcesStatsProvider = FutureProvider<ResourcesStats>((ref) {
  ref.watch(signedInIdProvider);
  final country = ref.watch(countryFilterProvider);
  return ref.watch(resourcesRepositoryProvider).stats(countryCode: country?.dbCode);
});
