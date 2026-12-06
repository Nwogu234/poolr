import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'json.dart';
import 'resources_mapper.dart';

/// [ResourcesRepository] on the backend: `resources_feed`, `rsvp_event`
/// and `community_stats`.
///
/// Card images are private storage paths (`resource-images/<uid>/…` for
/// posts, `logos/vendor/<id>/…` for "New on Poolr" vendors). The feed
/// swaps each for a short-lived signed URL, so [ResourceCard.imagePath]
/// holds a ready https link (or null when it could not be signed) and the
/// screen's image provider passes it through unchanged.
class SupabaseResourcesRepository implements ResourcesRepository {
  SupabaseResourcesRepository(this._api, {this.imageLinkLife = const Duration(minutes: 15)});

  final PoolrApi _api;

  /// How long a signed image link works. Short: the feed is re-fetched on
  /// every visit and each page signs its own images.
  final Duration imageLinkLife;

  static const postImageBucket = 'resource-images';
  static const logoBucket = 'logos';

  /// `p_limit` is capped at 50 by the backend.
  static const maxLimit = 50;

  @override
  Future<List<ResourceCard>> feed(
    String businessId, {
    ResourceFilter filter = ResourceFilter.forYou,
    DateTime? before,
    int limit = 20,
  }) async {
    final data = await _api.rpc<Object?>(
      'resources_feed',
      params: {
        'p_business_id': businessId,
        'p_filter': filter.code,
        'p_before': before?.toUtc().toIso8601String(),
        'p_limit': limit.clamp(1, maxLimit),
      },
    );
    final cards = resourceCardsFromJson(data);
    return Future.wait(cards.map(_withSignedImage));
  }

  Future<ResourceCard> _withSignedImage(ResourceCard c) async {
    final path = c.imagePath;
    if (path == null) return c;
    String? url;
    if (_safePath(path)) {
      final bucket = c.kind == ResourceKind.newVendor ? logoBucket : postImageBucket;
      try {
        url = await _api.signedUrl(bucket, path, expiresIn: imageLinkLife);
      } on Exception {
        url = null; // No image rather than no feed.
      }
    }
    return _withImage(c, url);
  }

  /// Only plain relative storage paths are signed.
  static bool _safePath(String p) => !p.startsWith('/') && !p.contains('..') && !p.contains('://') && !p.contains('\\');

  static ResourceCard _withImage(ResourceCard c, String? url) => ResourceCard(
    id: c.id,
    kind: c.kind,
    title: c.title,
    at: c.at,
    authorName: c.authorName,
    body: c.body,
    link: c.link,
    imagePath: url,
    eventAt: c.eventAt,
    town: c.town,
    readMinutes: c.readMinutes,
    isSponsored: c.isSponsored,
    vendorId: c.vendorId,
    categoryId: c.categoryId,
    going: c.going,
    iAmGoing: c.iAmGoing,
    brandColor: c.brandColor,
  );

  @override
  Future<int> rsvp(String postId, {required bool going}) async {
    final data = await _api.rpc<Object?>('rsvp_event', params: {'p_post_id': postId, 'p_going': going});
    return integer(object(data)['going']) ?? 0;
  }

  @override
  Future<CommunityStats> communityStats(String businessId) async {
    final data = await _api.rpc<Object?>('community_stats', params: {'p_business_id': businessId});
    return communityStatsFromJson(object(data));
  }
}
