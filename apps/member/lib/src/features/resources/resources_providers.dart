import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/feed/supabase_resources_repository.dart';
import '../../providers.dart';

/// Resources feed data. Mock until the Supabase implementation lands.
final resourcesRepositoryProvider = Provider<ResourcesRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseResourcesRepository(ref.watch(poolrApiProvider))
      : MockResourcesRepository(),
);

/// Turns a card's image into an image URL. With the backend the repository
/// has already swapped the storage path for a short-lived signed https link.
/// Null in mock: the sponsored image shows as a plain panel.
final resourcesImageUrlProvider = Provider<String? Function(String path)>(
  (ref) => ref.watch(useBackendProvider) ? (url) => url : (_) => null,
);

/// Opens a post's link ("Get it free", "Read the guide") outside the app.
final resourcesOpenLinkProvider = Provider<Future<void> Function(Uri)>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

class _Filter extends Notifier<ResourceFilter> {
  @override
  ResourceFilter build() => ResourceFilter.forYou;

  void select(ResourceFilter f) => state = f;
}

/// The selected chip.
final resourcesFilterProvider = NotifierProvider.autoDispose<_Filter, ResourceFilter>(_Filter.new);

/// "Your community" card.
final communityStatsProvider = FutureProvider.autoDispose<CommunityStats>((ref) async {
  final user = await ref.watch(currentUserProvider.future);
  return ref.watch(resourcesRepositoryProvider).communityStats(user?.businessId ?? '');
});

/// The cards loaded so far for one filter.
class ResourcesFeed {
  const ResourcesFeed({required this.cards, required this.hasMore, this.loadingMore = false});

  final List<ResourceCard> cards;
  final bool hasMore;
  final bool loadingMore;

  ResourcesFeed copyWith({List<ResourceCard>? cards, bool? hasMore, bool? loadingMore}) => ResourcesFeed(
    cards: cards ?? this.cards,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
  );
}

/// Pages through `resources_feed` and keeps RSVPs in step.
class ResourcesFeedController extends AsyncNotifier<ResourcesFeed> {
  ResourcesFeedController(this.filter);

  final ResourceFilter filter;

  static const pageSize = 20;

  Future<String> _businessId() async => (await ref.read(currentUserProvider.future))?.businessId ?? '';

  /// A page is full when it has [pageSize] cards that are not sponsored
  /// and not "new vendor" extras.
  static bool _full(List<ResourceCard> page) =>
      page.where((c) => !c.isSponsored && c.kind != ResourceKind.newVendor).length >= pageSize;

  @override
  Future<ResourcesFeed> build() async {
    ref.watch(currentUserProvider);
    final page = await ref
        .watch(resourcesRepositoryProvider)
        .feed(await _businessId(), filter: filter, limit: pageSize);
    return ResourcesFeed(cards: page, hasMore: _full(page));
  }

  Future<void> loadMore() async {
    final now = state.value;
    if (now == null || !now.hasMore || now.loadingMore) return;
    // Next page: before the `at` of the last card that is not sponsored.
    final last = now.cards.lastWhere((c) => !c.isSponsored, orElse: () => now.cards.last);
    state = AsyncData(now.copyWith(loadingMore: true));
    try {
      final page = await ref
          .read(resourcesRepositoryProvider)
          .feed(await _businessId(), filter: filter, before: last.at, limit: pageSize);
      final seen = {for (final c in now.cards) '${c.kind.code}:${c.id}'};
      final fresh = [
        for (final c in page)
          if (seen.add('${c.kind.code}:${c.id}')) c,
      ];
      state = AsyncData(ResourcesFeed(cards: [...now.cards, ...fresh], hasMore: _full(page)));
    } catch (_) {
      state = AsyncData(now.copyWith(hasMore: false));
    }
  }

  /// `rsvp_event`. Throws on failure; the card is unchanged then.
  Future<void> rsvp(ResourceCard card, {required bool going}) async {
    final count = await ref.read(resourcesRepositoryProvider).rsvp(card.id, going: going);
    final now = state.value;
    if (now == null) return;
    state = AsyncData(
      now.copyWith(
        cards: [
          for (final c in now.cards)
            if (c.kind == ResourceKind.event && c.id == card.id) c.copyWith(going: count, iAmGoing: going) else c,
        ],
      ),
    );
  }
}

final resourcesFeedProvider = AsyncNotifierProvider.autoDispose
    .family<ResourcesFeedController, ResourcesFeed, ResourceFilter>(ResourcesFeedController.new);
