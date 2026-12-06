import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What kind of post it is (`resource_posts.kind`). The label is the pill
/// on the post card.
enum ResourceKind {
  freebie('Freebie'),
  newVendor('New vendor'),
  guide('Guide'),
  memberGuide('Member guide'),
  event('Event'),
  sponsored('Sponsored');

  const ResourceKind(this.label);

  final String label;
}

/// What staff do with a post (`moderate_post` p_action).
enum ModerationAction { publish, reject, ask }

/// One post waiting for a person to check it (board A6). Title, body and
/// Claude's check are untrusted text: shown as plain text only.
class ResourcePost {
  const ResourcePost({
    required this.id,
    required this.kind,
    required this.from,
    required this.country,
    required this.title,
    required this.body,
    this.vendorName,
    this.sponsorPriceMinor,
    this.currency = 'GBP',
    this.sponsorWeeks,
    this.submitted,
    this.aiCheck,
  });

  final String id;
  final ResourceKind kind;

  /// Who posted it, as the meta line shows it ("Ledgerly", "Member: Cut & Co").
  final String from;

  /// Two-letter code, e.g. 'UK'.
  final String country;
  final String title;
  final String body;

  /// Set when a vendor posted it; staff can ask that vendor a question.
  final String? vendorName;

  /// What the vendor pays for a sponsored post, and for how long.
  final int? sponsorPriceMinor;
  final String currency;
  final int? sponsorWeeks;

  /// "Submitted 2 Dec", as the board shows it.
  final String? submitted;

  /// Claude's check, already starting "Claude:".
  final String? aiCheck;
}

/// "This month" figures beside the posts.
class ResourcesMonth {
  const ResourcesMonth({required this.sponsoredRevenueMinor, required this.currency, required this.postsPublished});

  final int sponsoredRevenueMinor;
  final String currency;
  final int postsPublished;
}

/// Sample posts from board A6 until the admin views are wired.
const samplePosts = [
  ResourcePost(
    id: 'post_gdpr_pack',
    kind: ResourceKind.sponsored,
    from: 'Ledgerly',
    vendorName: 'Ledgerly',
    sponsorPriceMinor: 35000,
    sponsorWeeks: 2,
    country: 'UK',
    submitted: 'Submitted 2 Dec',
    title: 'Free GDPR template pack for small firms',
    body: 'Five ready-to-use templates, checked by a solicitor. Download free, no sign-up needed.',
    aiCheck:
        'Claude: claims "checked by a solicitor". Ask for the name of the firm. Link works, no sign-up wall found.',
  ),
  ResourcePost(
    id: 'post_card_fees',
    kind: ResourceKind.guide,
    from: 'Member: Cut & Co',
    country: 'UK',
    title: 'How we cut our card fees by a third',
    body: 'What we asked our bank, and the three questions that worked.',
  ),
];

const sampleResourcesMonth = ResourcesMonth(sponsoredRevenueMinor: 420000, currency: 'GBP', postsPublished: 86);

/// The feed rules shown on A6.
const feedRules = [
  'Sponsored only from vetted vendors.',
  'Always labelled "Sponsored".',
  'At most 1 in 6 posts sponsored.',
  'Paying never changes a grade.',
];

/// Posts waiting for a check. Replaced by the admin resources view and the
/// `moderate_post` RPC when wiring lands.
final resourcePostsProvider = NotifierProvider<ResourcePostsNotifier, List<ResourcePost>>(ResourcePostsNotifier.new);

class ResourcePostsNotifier extends Notifier<List<ResourcePost>> {
  @override
  List<ResourcePost> build() => samplePosts;

  /// Mirrors `moderate_post(p_post_id, p_action, p_note?)`. Publish and
  /// reject take the post off the list; ask keeps it waiting.
  String moderate(String postId, ModerationAction action, {String? note}) {
    switch (action) {
      case ModerationAction.publish:
      case ModerationAction.reject:
        state = [
          for (final p in state)
            if (p.id != postId) p,
        ];
        return action == ModerationAction.publish ? 'published' : 'rejected';
      case ModerationAction.ask:
        return 'pending';
    }
  }
}

/// "This month" figures. Replaced by the admin resources view when wiring lands.
final resourcesMonthProvider = Provider<ResourcesMonth>((ref) => sampleResourcesMonth);
