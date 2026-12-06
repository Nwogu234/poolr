import 'package:meta/meta.dart';

import 'money.dart';

/// `resource_posts.kind`, plus `new_vendor` for vendors approved in the
/// last 30 days, as `resources_feed` returns them.
enum ResourceKind {
  freebie('freebie'),
  newVendor('new_vendor'),
  guide('guide'),
  memberGuide('member_guide'),
  event('event'),
  sponsored('sponsored');

  const ResourceKind(this.code);

  final String code;

  static ResourceKind fromCode(String code) => values.firstWhere((k) => k.code == code);
}

/// `resources_feed`'s `p_filter`: the chips at the top of the feed.
enum ResourceFilter {
  forYou('for_you'),
  freebies('freebies'),
  newOnPoolr('new'),
  guides('guides'),
  events('events');

  const ResourceFilter(this.code);

  final String code;
}

/// One card of `resources_feed`. Title and body are written by vendors,
/// members or staff: show them as plain text only.
@immutable
class ResourceCard {
  const ResourceCard({
    required this.id,
    required this.kind,
    required this.title,
    required this.at,
    required this.authorName,
    this.body,
    this.link,
    this.imagePath,
    this.eventAt,
    this.town,
    this.readMinutes,
    this.isSponsored = false,
    this.vendorId,
    this.categoryId,
    this.going = 0,
    this.iAmGoing = false,
    this.brandColor,
  });

  /// Post id, or the vendor id for [ResourceKind.newVendor] cards.
  final String id;
  final ResourceKind kind;
  final String title;
  final String? body;

  /// Where "Get it free" or "Read the guide" goes (checked by staff).
  final String? link;

  /// `resources/{post_id}/…` (sponsored image) or the vendor's logo.
  final String? imagePath;
  final DateTime? eventAt;
  final String? town;
  final int? readMinutes;

  /// Publish time; the next page starts before the last non-sponsored `at`.
  final DateTime at;
  final bool isSponsored;
  final String authorName;
  final String? vendorId;
  final String? categoryId;

  /// Events: how many are going, and whether I am.
  final int going;
  final bool iAmGoing;

  /// The vendor's brand colour (ARGB) for its logo tile. Not in the
  /// contract yet: the feed has no logo or colour for vendor posts.
  final int? brandColor;

  ResourceCard copyWith({int? going, bool? iAmGoing}) => ResourceCard(
    id: id,
    kind: kind,
    title: title,
    at: at,
    authorName: authorName,
    body: body,
    link: link,
    imagePath: imagePath,
    eventAt: eventAt,
    town: town,
    readMinutes: readMinutes,
    isSponsored: isSponsored,
    vendorId: vendorId,
    categoryId: categoryId,
    going: going ?? this.going,
    iAmGoing: iAmGoing ?? this.iAmGoing,
    brandColor: brandColor,
  );
}

/// `community_stats.top_category`.
@immutable
class CommunityTopCategory {
  const CommunityTopCategory({required this.name, required this.formingPools});

  final String name;
  final int formingPools;
}

/// `community_stats`: the "Your community" card.
@immutable
class CommunityStats {
  const CommunityStats({
    required this.town,
    required this.sector,
    required this.youSaved,
    this.savedThisYear,
    this.businessesPooling,
    this.topCategory,
  });

  final String? town;
  final String? sector;

  /// Null until enough businesses in the group pool (`community.min_group`).
  final Money? savedThisYear;
  final int? businessesPooling;
  final Money youSaved;
  final CommunityTopCategory? topCategory;
}
