import '../models/money.dart';
import '../models/resources.dart';
import '../repositories/resources_repository.dart';

/// Serves the board 11 posts and community card.
class MockResourcesRepository implements ResourcesRepository {
  MockResourcesRepository({List<ResourceCard>? cards, CommunityStats? community})
    : _cards = [...(cards ?? ResourcesSampleData.feed)],
      _community = community ?? ResourcesSampleData.community;

  final List<ResourceCard> _cards;
  final CommunityStats _community;

  static bool _matches(ResourceCard c, ResourceFilter f) => switch (f) {
    ResourceFilter.forYou => true,
    ResourceFilter.freebies => c.kind == ResourceKind.freebie,
    ResourceFilter.newOnPoolr => c.kind == ResourceKind.newVendor,
    ResourceFilter.guides => c.kind == ResourceKind.guide || c.kind == ResourceKind.memberGuide,
    ResourceFilter.events => c.kind == ResourceKind.event,
  };

  @override
  Future<List<ResourceCard>> feed(
    String businessId, {
    ResourceFilter filter = ResourceFilter.forYou,
    DateTime? before,
    int limit = 20,
  }) async {
    final out = <ResourceCard>[];
    var taken = 0;
    for (final c in _cards) {
      if (before != null && !c.at.isBefore(before)) continue;
      if (c.isSponsored) {
        if (filter == ResourceFilter.forYou && taken > 0) out.add(c);
        continue;
      }
      if (!_matches(c, filter)) continue;
      if (taken == limit) break;
      out.add(c);
      taken++;
    }
    return out;
  }

  @override
  Future<int> rsvp(String postId, {required bool going}) async {
    final i = _cards.indexWhere((c) => c.id == postId && c.kind == ResourceKind.event);
    if (i < 0) throw Exception('NOT_FOUND');
    final c = _cards[i];
    if (c.iAmGoing != going) {
      _cards[i] = c.copyWith(iAmGoing: going, going: c.going + (going ? 1 : -1));
    }
    return _cards[i].going;
  }

  @override
  Future<CommunityStats> communityStats(String businessId) async => _community;
}

/// Board 11 example content.
abstract final class ResourcesSampleData {
  static final feed = <ResourceCard>[
    ResourceCard(
      id: 'r_ledgerly_vat',
      kind: ResourceKind.freebie,
      title: 'Free VAT-ready invoice templates',
      body: 'Ten templates that meet HMRC rules, ready for Word or Google Docs. No sign-up needed.',
      link: 'https://example.com/ledgerly/vat-templates',
      at: DateTime(2026, 12, 6, 9),
      authorName: 'Ledgerly',
      vendorId: 'v_ledgerly',
      brandColor: 0xFF6941C6,
    ),
    ResourceCard(
      id: 'v_clearcall',
      kind: ResourceKind.newVendor,
      title: 'Business phone system, first pool forming',
      body: 'One number for your whole team, on mobile and desktop. Vetted this week, first inspection due in March.',
      at: DateTime(2026, 12, 5, 12),
      authorName: 'Clearcall',
      vendorId: 'v_clearcall',
      brandColor: 0xFF0F766E,
    ),
    ResourceCard(
      id: 'r_sponsored_1',
      kind: ResourceKind.sponsored,
      title: '[Advert headline]',
      body: 'Sponsored posts are always labelled and never look like Poolr deals or grades.',
      imagePath: 'r_sponsored_1/advert.png',
      at: DateTime(2026, 12, 5, 9),
      authorName: '[Advertiser name]',
      isSponsored: true,
      vendorId: 'v_advertiser',
    ),
    ResourceCard(
      id: 'r_mtd_guide',
      kind: ResourceKind.guide,
      title: 'Making Tax Digital: what software you actually need',
      body: 'A plain checklist for sole traders and small companies, with the pools that cover it.',
      link: 'https://poolr.co.uk/guides/making-tax-digital',
      readMinutes: 5,
      at: DateTime(2026, 12, 4, 9),
      authorName: 'Poolr',
    ),
    ResourceCard(
      id: 'r_leeds_meetup',
      kind: ResourceKind.event,
      title: 'Leeds business meetup',
      body: 'Meet other Poolr businesses near you. A good place to find people for your next pool.',
      eventAt: DateTime(2026, 12, 10, 18),
      town: 'Leeds',
      going: 23,
      at: DateTime(2026, 12, 3, 9),
      authorName: 'Poolr',
    ),
  ];

  static const community = CommunityStats(
    town: 'Leeds',
    sector: 'healthcare',
    savedThisYear: Money.whole(41300, 'GBP'),
    businessesPooling: 64,
    youSaved: Money.whole(418, 'GBP'),
    topCategory: CommunityTopCategory(name: 'Payroll', formingPools: 3),
  );
}
