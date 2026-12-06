import 'package:poolr_core/poolr_core.dart';

import 'json.dart';

/// One card of `resources_feed`, or null when the row has a kind this app
/// does not know or lacks its id, title or time.
ResourceCard? resourceCardFromJson(Map<String, Object?> j) {
  final code = j['kind'];
  final kind = ResourceKind.values.where((k) => k.code == code).firstOrNull;
  final id = str(j['id']);
  final title = str(j['title']);
  final at = time(j['at']);
  if (kind == null || id == null || title == null || at == null) return null;
  return ResourceCard(
    id: id,
    kind: kind,
    title: title,
    body: str(j['body']),
    link: str(j['link']),
    imagePath: str(j['image_path']),
    eventAt: time(j['event_at']),
    town: str(j['town']),
    readMinutes: integer(j['read_minutes']),
    at: at,
    isSponsored: boolean(j['is_sponsored']) || kind == ResourceKind.sponsored,
    authorName: str(j['author_name']) ?? '',
    vendorId: str(j['vendor_id']),
    categoryId: str(j['category_id']),
    going: integer(j['going']) ?? 0,
    iAmGoing: boolean(j['i_am_going']),
    // CONTRACT GAP: resources_feed has no brand colour for vendor cards;
    // the screen falls back to navy.
  );
}

/// The `resources_feed` array; unknown rows are skipped.
List<ResourceCard> resourceCardsFromJson(Object? data) => [
  if (data is List)
    for (final row in data)
      if (row is Map) ?resourceCardFromJson(row.cast<String, Object?>()),
];

/// `community_stats`. The two group totals stay null until enough
/// businesses in the group pool.
CommunityStats communityStatsFromJson(Map<String, Object?> j) {
  final currency = str(j['currency']) ?? 'GBP';
  Money? money(Object? v) {
    final minor = integer(v);
    return minor == null ? null : Money(minor, currency);
  }

  final top = j['top_category'];
  final topMap = top is Map ? top.cast<String, Object?>() : null;
  final topName = topMap == null ? null : str(topMap['name']);
  return CommunityStats(
    town: str(j['town']),
    sector: str(j['sector']),
    savedThisYear: money(j['saved_this_year_minor']),
    businessesPooling: integer(j['businesses_pooling']),
    youSaved: money(j['you_saved_minor']) ?? Money(0, currency),
    topCategory: topName == null
        ? null
        : CommunityTopCategory(name: topName, formingPools: integer(topMap!['forming_pools']) ?? 0),
  );
}
