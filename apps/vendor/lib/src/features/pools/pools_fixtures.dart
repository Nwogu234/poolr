import 'package:poolr_supabase/poolr_supabase.dart';

/// Board V4 and M3 on sample data: Payflow's two products, eleven pools,
/// their members and Pool 7's question, shaped like `vendor_pools`,
/// `pool_members` and `pool_comments`. Posting, pinning and confirming a
/// set-up change this data, so a refetch shows the change.
///
/// Pools are listed in the board's order (the backend sorts by product
/// name, then pool number); the screen puts pools that need the vendor first.
void registerPoolsFixtures(FakePoolrApi api, {DateTime Function() clock = DateTime.now}) {
  final products = [
    _product('payflow-payroll', 'Payflow Payroll', pools: 9, businesses: 38, tiers: const [3800, 3400, 3000]),
    _product('payflow-pensions', 'Payflow Pensions', pools: 2, businesses: 7, tiers: const [2600, 2400, 2200]),
  ];
  final pools = [
    _pool(
      'pool-7',
      'payflow-payroll',
      7,
      'Leeds Salons',
      seats: 4,
      price: 3400,
      started: '2026-09-08',
      renews: '2026-12-28',
      nextTier: (5, 3000),
      needsReply: true,
    ),
    _pool(
      'pool-1',
      'payflow-payroll',
      1,
      'Harrogate Vets',
      seats: 5,
      price: 3000,
      started: '2025-12-19',
      renews: '2026-12-19',
      seatOpening: '2027-01-04',
    ),
    _pool('pool-9', 'payflow-payroll', 9, 'Bright Dental', seats: 2, price: 3800, nextTier: (3, 3800)),
    _pool(
      'pool-8',
      'payflow-payroll',
      8,
      'York Cafés',
      seats: 3,
      price: 3800,
      started: '2026-10-24',
      renews: '2026-12-24',
      nextTier: (4, 3400),
    ),
    _pool(
      'pool-4',
      'payflow-payroll',
      4,
      'Sheffield Builders',
      seats: 5,
      price: 3000,
      started: '2026-06-26',
      renews: '2026-12-26',
    ),
    _pool('pool-6', 'payflow-payroll', 6, 'Manchester Gyms', seats: 1, price: 3800, nextTier: (3, 3800)),
    _pool(
      'pool-2',
      'payflow-payroll',
      2,
      'Bradford Opticians',
      seats: 5,
      price: 3000,
      started: '2026-02-27',
      renews: '2026-12-27',
    ),
    _pool(
      'pool-3',
      'payflow-payroll',
      3,
      'Wakefield Florists',
      seats: 5,
      price: 3000,
      started: '2026-03-30',
      renews: '2026-12-30',
    ),
    _pool(
      'pool-5',
      'payflow-payroll',
      5,
      'Hull Estate Agents',
      seats: 5,
      price: 3000,
      started: '2026-07-29',
      renews: '2026-12-29',
    ),
    _pool(
      'pool-p1',
      'payflow-pensions',
      1,
      'Leeds Dentists',
      seats: 5,
      price: 2200,
      started: '2026-03-25',
      renews: '2026-12-25',
    ),
    _pool('pool-p2', 'payflow-pensions', 2, 'York Vets', seats: 2, price: 2600, nextTier: (3, 2600)),
  ];

  final members = <String, List<Map<String, Object?>>>{
    'pool-7': [
      _member('s-7-2', 'Cut & Co', joined: '2026-09-01', started: '2026-09-08'),
      _member('s-7-3', 'Hair by Nia', joined: '2026-09-03', started: '2026-09-08'),
      _member('s-7-4', 'The Barber Room', joined: '2026-09-07', started: '2026-09-08'),
      _member(
        's-7-1',
        'Glow Studio',
        joined: '2026-12-02',
        started: '2026-12-02',
        setupDue: '2026-12-11',
        confirmed: false,
      ),
    ],
    'pool-1': [
      _member('s-1-1', 'Ripon Road Vets', joined: '2025-12-10', started: '2025-12-19'),
      _member('s-1-2', 'Valley Animal Clinic', joined: '2025-12-12', started: '2025-12-19'),
      _member('s-1-3', 'Paws & Claws', joined: '2025-12-15', started: '2025-12-19', status: 'notice'),
      _member('s-1-4', 'Stray Lane Vets', joined: '2026-01-14', started: '2026-01-14'),
      _member('s-1-5', 'Knaresborough Pets', joined: '2026-03-09', started: '2026-03-09'),
    ],
    'pool-9': [_pledged('s-9-1', 'Bright Dental', '2026-11-28'), _pledged('s-9-2', 'Smile Leeds', '2026-12-01')],
    'pool-8': [
      _member('s-8-1', 'Bean There', joined: '2026-10-12', started: '2026-10-24'),
      _member('s-8-2', 'The Shambles Café', joined: '2026-10-18', started: '2026-10-24'),
      _member('s-8-3', 'Minster Coffee', joined: '2026-10-24', started: '2026-10-24'),
    ],
    'pool-4': [
      _member('s-4-1', 'Steel City Build', joined: '2026-06-10', started: '2026-06-26'),
      _member('s-4-2', 'Don Valley Joinery', joined: '2026-06-15', started: '2026-06-26'),
      _member('s-4-3', 'Hillsborough Roofing', joined: '2026-06-26', started: '2026-06-26'),
      _member('s-4-4', 'Peak Plastering', joined: '2026-07-08', started: '2026-07-08'),
      _member('s-4-5', 'Kelham Brickwork', joined: '2026-08-11', started: '2026-08-11'),
    ],
    'pool-6': [_pledged('s-6-1', 'Ancoats Strength', '2026-11-30')],
    'pool-2': [
      _member('s-2-1', 'Clear Sight', joined: '2026-02-09', started: '2026-02-27'),
      _member('s-2-2', 'Manningham Eyecare', joined: '2026-02-16', started: '2026-02-27'),
      _member('s-2-3', 'Focus Opticians', joined: '2026-02-27', started: '2026-02-27'),
      _member('s-2-4', 'Saltaire Optical', joined: '2026-03-12', started: '2026-03-12'),
      _member('s-2-5', 'Ilkley Eyes', joined: '2026-04-20', started: '2026-04-20'),
    ],
    'pool-3': [
      _member('s-3-1', 'Petal & Stem', joined: '2026-03-10', started: '2026-03-30'),
      _member('s-3-2', 'The Flower Cart', joined: '2026-03-18', started: '2026-03-30'),
      _member('s-3-3', 'Bloom Wakefield', joined: '2026-03-30', started: '2026-03-30'),
      _member('s-3-4', 'Wild Rose Florist', joined: '2026-04-14', started: '2026-04-14'),
      _member('s-3-5', 'Ossett Flowers', joined: '2026-05-06', started: '2026-05-06'),
    ],
    'pool-5': [
      _member('s-5-1', 'Humber Homes', joined: '2026-07-08', started: '2026-07-29'),
      _member('s-5-2', 'Marina Lettings', joined: '2026-07-15', started: '2026-07-29'),
      _member('s-5-3', 'Old Town Property', joined: '2026-07-29', started: '2026-07-29'),
      _member('s-5-4', 'Beverley Road Sales', joined: '2026-08-19', started: '2026-08-19'),
      _member('s-5-5', 'Hessle Estates', joined: '2026-09-02', started: '2026-09-02'),
    ],
    'pool-p1': [
      _member('s-p1-1', 'Headingley Dental', joined: '2026-03-04', started: '2026-03-25'),
      _member('s-p1-2', 'Roundhay Smiles', joined: '2026-03-11', started: '2026-03-25'),
      _member('s-p1-3', 'Chapel Allerton Dental', joined: '2026-03-25', started: '2026-03-25'),
      _member('s-p1-4', 'Kirkstall Dental Care', joined: '2026-04-08', started: '2026-04-08'),
      _member('s-p1-5', 'Bright Dental', joined: '2026-05-13', started: '2026-05-13'),
    ],
    'pool-p2': [
      _pledged('s-p2-1', 'Clifton Moor Vets', '2026-11-25'),
      _pledged('s-p2-2', 'Ouse Valley Vets', '2026-12-03'),
    ],
  };

  // Oldest first here; `pool_comments` answers newest first.
  final comments = <String, List<Map<String, Object?>>>{
    'pool-7': [
      {
        'id': 'c-7-1',
        'parent_id': null,
        'body': 'Can we import our old payroll from Sage before the first run?',
        'created_at': '2026-12-05T10:00:00Z',
        'edited_at': null,
        'is_question': true,
        'answered_at': null,
        'pinned': false,
        'is_vendor': false,
        'is_poolr': false,
        'deleted': false,
        'author_first_name': 'Jade',
        'author_business_name': 'Glow Studio',
        'author_standing': 'good',
        'likes': 0,
        'liked_by_me': false,
        'is_mine': false,
      },
    ],
  };

  Map<String, Object?> poolOf(Object? id) =>
      pools.firstWhere((p) => p['pool_id'] == id, orElse: () => throw const PoolrRpcException('NOT_FOUND'));
  Map<String, Object?> commentOf(Object? id) {
    for (final list in comments.values) {
      for (final c in list) {
        if (c['id'] == id) return c;
      }
    }
    throw const PoolrRpcException('NOT_FOUND');
  }

  Map<String, Object?> seatOf(Object? id) {
    for (final list in members.values) {
      for (final m in list) {
        if (m['seat_id'] == id) return m;
      }
    }
    throw const PoolrRpcException('NOT_FOUND');
  }

  api.onRpc('vendor_pools', (p) {
    final product = p['p_product_id'];
    bool keep(Map<String, Object?> row) => product == null || row['product_id'] == product;
    return {
      'products': [
        for (final r in products)
          if (keep(r)) {...r},
      ],
      'pools': [
        for (final r in pools)
          if (keep(r)) {...r},
      ],
    };
  });

  api.onRpc('pool_members', (p) {
    poolOf(p['p_pool_id']);
    return [
      for (final m in members[p['p_pool_id']] ?? const <Map<String, Object?>>[]) {...m},
    ];
  });

  api.onRpc('pool_comments', (p) {
    poolOf(p['p_pool_id']);
    final list = comments[p['p_pool_id']] ?? const <Map<String, Object?>>[];
    return {
      'vendor_reply_hours': 3.5,
      'comments': [
        for (final c in list.reversed) {...c},
      ],
    };
  });

  var posted = 0;
  api.onRpc('vendor_post_comment', (p) {
    final pool = poolOf(p['p_pool_id']);
    final body = ((p['p_body'] as String?) ?? '').trim();
    if (body.isEmpty) throw const PoolrRpcException('INVALID_INPUT', hint: 'Comments are 1 to 2,000 characters.');
    final now = clock().toUtc().toIso8601String();
    final parentId = p['p_parent_id'];
    final list = comments.putIfAbsent(pool['pool_id']! as String, () => []);
    final id = 'c-${pool['number']}-v${++posted}';
    list.add({
      'id': id,
      'parent_id': parentId,
      'body': body,
      'created_at': now,
      'edited_at': null,
      'is_question': false,
      'answered_at': null,
      'pinned': false,
      'is_vendor': true,
      'is_poolr': false,
      'deleted': false,
      'author_first_name': 'Tom',
      'author_business_name': 'Payflow',
      'author_standing': null,
      'likes': 0,
      'liked_by_me': false,
      'is_mine': true,
    });
    if (parentId != null) {
      final parent = commentOf(parentId);
      if (parent['is_question'] == true) parent['answered_at'] ??= now;
    }
    pool['needs_reply'] = list.any((c) => c['is_question'] == true && c['answered_at'] == null);
    return {'comment_id': id};
  });

  api.onRpc('pin_comment', (p) {
    final c = commentOf(p['p_comment_id']);
    if (c['is_vendor'] != true || c['is_poolr'] == true) throw const PoolrRpcException('NOT_ALLOWED');
    c['pinned'] = p['p_pinned'] == true;
    return {'ok': true};
  });

  api.onRpc('confirm_setup', (p) {
    // Seats from other boards (the Payouts sample) aren't in these pools.
    final known = members.values.any((l) => l.any((m) => m['seat_id'] == p['p_seat_id']));
    if (!known) return {'ok': true};
    final seat = seatOf(p['p_seat_id']);
    if (seat['status'] != 'active' && seat['status'] != 'notice') throw const PoolrRpcException('NOT_FOUND');
    seat['setup_confirmed_at'] ??= clock().toUtc().toIso8601String();
    return {'ok': true};
  });

  var removals = 0;
  api.onRpc('request_member_removal', (p) {
    final seat = seatOf(p['p_seat_id']);
    if (seat['status'] != 'active' && seat['status'] != 'notice') throw const PoolrRpcException('WRONG_STATE');
    return {'dispute_id': 'd-removal-${++removals}'};
  });
}

String _at(String day) => '${day}T12:00:00Z';

Map<String, Object?> _product(
  String id,
  String name, {
  required int pools,
  required int businesses,
  required List<int> tiers,
}) => {
  'product_id': id,
  'name': name,
  'status': 'live',
  'start_at': 3,
  'normal_price_minor': 4500,
  'currency': 'GBP',
  'tiers': [
    for (var i = 0; i < tiers.length; i++) {'seats': 3 + i, 'price_minor': tiers[i]},
  ],
  'pools': pools,
  'businesses': businesses,
};

Map<String, Object?> _pool(
  String id,
  String productId,
  int number,
  String name, {
  required int seats,
  required int price,
  String? started,
  String? renews,
  (int, int)? nextTier,
  String? seatOpening,
  bool needsReply = false,
}) => {
  'pool_id': id,
  'product_id': productId,
  'number': number,
  'label': 'Pool $number · $name',
  'status': started == null ? 'forming' : 'live',
  'seats_now': seats,
  'max_seats': 5,
  'start_at': 3,
  'seats_to_start': seats >= 3 ? 0 : 3 - seats,
  'price_now_minor': price,
  'currency': 'GBP',
  'started_at': started == null ? null : _at(started),
  'needs_reply': needsReply,
  'renews_at': renews == null ? null : _at(renews),
  'next_tier': nextTier == null ? null : {'seats': nextTier.$1, 'price_minor': nextTier.$2},
  'seat_opening_at': seatOpening == null ? null : _at(seatOpening),
};

/// An active member (or one giving notice) whose set-up is done unless
/// [confirmed] is false.
Map<String, Object?> _member(
  String seatId,
  String name, {
  required String joined,
  required String started,
  String? setupDue,
  bool confirmed = true,
  String status = 'active',
}) => {
  'seat_id': seatId,
  'business_name': name,
  'business_logo_path': null,
  'first_name': null,
  'standing': 'good',
  'status': status,
  'joined_at': _at(joined),
  'is_mine': false,
  'started_at': _at(started),
  'setup_due_at': _at(setupDue ?? started),
  'setup_confirmed_at': confirmed ? _at(started) : null,
  'received_at': null,
};

Map<String, Object?> _pledged(String seatId, String name, String joined) => {
  'seat_id': seatId,
  'business_name': name,
  'business_logo_path': null,
  'first_name': null,
  'standing': 'good',
  'status': 'pledged',
  'joined_at': _at(joined),
  'is_mine': false,
  'started_at': null,
  'setup_due_at': null,
  'setup_confirmed_at': null,
  'received_at': null,
};
