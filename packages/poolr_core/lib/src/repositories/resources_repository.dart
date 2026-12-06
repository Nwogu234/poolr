import '../models/resources.dart';

/// The Resources feed (board 11).
abstract interface class ResourcesRepository {
  /// `resources_feed`. Pass [before] = the `at` of the last card that is
  /// not sponsored to get the next page.
  Future<List<ResourceCard>> feed(
    String businessId, {
    ResourceFilter filter = ResourceFilter.forYou,
    DateTime? before,
    int limit = 20,
  });

  /// `rsvp_event`; `going: false` cancels. Returns how many are going.
  Future<int> rsvp(String postId, {required bool going});

  /// `community_stats`.
  Future<CommunityStats> communityStats(String businessId);
}
