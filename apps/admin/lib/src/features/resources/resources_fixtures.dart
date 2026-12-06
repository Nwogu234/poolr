import '../../data/admin_api.dart';
import '../../data/fake_admin_api.dart';

/// Contract-shaped sample answers for this page's RPCs (board A6 sample
/// data). A getter, so each [FakeAdminApi] gets its own posts: a review
/// moves a post out of the pending queue for that fake only.
Map<String, FakeHandler> get resourcesFixtures => _ResourcesFake().handlers;

class _ResourcesFake {
  /// `resource_review_queue` rows: `resource_posts` columns plus
  /// `author_name`. Fields starting `fixture_` are not in the contract yet
  /// (contract gap: sponsored price and length).
  final _posts = <Map<String, Object?>>[
    {
      'id': 'post_gdpr_pack',
      'kind': 'sponsored',
      'title': 'Free GDPR template pack for small firms',
      'body': 'Five ready-to-use templates, checked by a solicitor. Download free, no sign-up needed.',
      'link': 'https://ledgerly.example/gdpr-pack',
      'image_path': null,
      'author_id': 'user_ledgerly',
      'author_name': 'Ledgerly',
      'business_id': null,
      'vendor_id': 'vendor_ledgerly',
      'category_id': null,
      'country_code': 'GB',
      'town': null,
      'event_at': null,
      'read_minutes': null,
      'status': 'pending',
      'ai_check': {
        'notes': 'claims "checked by a solicitor". Ask for the name of the firm. Link works, no sign-up wall found.',
        'suggestion': 'question',
      },
      'review_note': null,
      'published_at': null,
      'created_at': '2026-12-02T10:00:00Z',
      'fixture_sponsor_price_minor': 35000,
      'fixture_sponsor_currency': 'GBP',
      'fixture_sponsor_weeks': 2,
    },
    {
      'id': 'post_card_fees',
      'kind': 'guide',
      'title': 'How we cut our card fees by a third',
      'body': 'What we asked our bank, and the three questions that worked.',
      'link': null,
      'image_path': null,
      'author_id': 'user_cut_and_co',
      'author_name': 'Cut & Co',
      'business_id': 'biz_cut_and_co',
      'vendor_id': null,
      'category_id': null,
      'country_code': 'GB',
      'town': null,
      'event_at': null,
      'read_minutes': 4,
      'status': 'pending',
      'ai_check': null,
      'review_note': null,
      'published_at': null,
      // The board shows no submitted date on this card.
    },
  ];

  var _published = 86;

  late final handlers = <String, FakeHandler>{
    'resource_review_queue': (p) {
      final status = p['p_status'] as String? ?? 'pending';
      final limit = (p['p_limit'] as num?)?.toInt() ?? 50;
      return [
        for (final post in _posts)
          if (post['status'] == status) {...post},
      ].take(limit).toList();
    },
    'resources_stats': (p) {
      final country = p['p_country_code'] as String?;
      final waiting = _posts.where(
        (e) => e['status'] == 'pending' && (country == null || e['country_code'] == country),
      );
      if (country != null && country != 'GB') {
        return {'posts_published': 0, 'waiting': waiting.length, 'sponsored_revenue_minor': null};
      }
      return {
        'posts_published': _published,
        'waiting': waiting.length,
        // The contract returns null for now; the board's figure keeps the
        // screen as designed until the backend counts it.
        'sponsored_revenue_minor': 420000,
      };
    },
    'review_resource_post': (p) {
      final action = p['p_action'] as String?;
      final note = (p['p_note'] as String?)?.trim() ?? '';
      if (!const ['publish', 'question', 'reject'].contains(action)) {
        throw const AdminApiException('INVALID_INPUT', 'Unknown action.');
      }
      if (action != 'publish' && note.isEmpty) {
        throw const AdminApiException('INVALID_INPUT', 'Add a note for the author.');
      }
      final post = _posts.where((e) => e['id'] == p['p_post_id']).firstOrNull;
      if (post == null) throw const AdminApiException('NOT_FOUND');
      if (post['status'] != 'pending' && post['status'] != 'question') throw const AdminApiException('WRONG_STATE');
      final status = switch (action) {
        'publish' => 'published',
        'question' => 'question',
        _ => 'rejected',
      };
      post['status'] = status;
      if (action != 'publish') post['review_note'] = note;
      if (status == 'published') _published++;
      return {'status': status};
    },
  };
}
