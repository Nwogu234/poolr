import 'package:poolr_core/poolr_core.dart';

/// Pure JSON -> model mapping for the pools and comments RPCs in
/// docs/contract/api-contract.md ("Deals and pools", "Pool page").

typedef Json = Map<String, Object?>;

DateTime? parseTime(Object? v) => v is String && v.isNotEmpty ? DateTime.parse(v).toUtc() : null;

DateTime _time(Object? v) => parseTime(v) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

int _int(Object? v) => v is num ? v.toInt() : 0;

int? _intOrNull(Object? v) => v is num ? v.toInt() : null;

String _str(Object? v) => v is String ? v : '';

bool _bool(Object? v) => v == true;

Money _money(Object? minor, String currency) => Money(_int(minor), currency);

Money? _moneyOrNull(Object? minor, String currency) => minor is num ? Money(minor.toInt(), currency) : null;

/// `pool_seats.status`: notice is "leaving"; left, removed and cancelled
/// seats are ended (read-only history).
SeatStatus seatStatusFrom(Object? v) => switch (v) {
  'pledged' => SeatStatus.pledged,
  'active' => SeatStatus.active,
  'notice' => SeatStatus.leaving,
  _ => SeatStatus.ended,
};

PoolStatus poolStatusFrom(Object? v) => switch (v) {
  'forming' => PoolStatus.forming,
  'live' => PoolStatus.live,
  'closed' => PoolStatus.closed,
  'merged' => PoolStatus.merged,
  _ => PoolStatus.ended,
};

DealType dealTypeFrom(Object? v) => switch (v) {
  'one_off' => DealType.oneOff,
  'lifetime' => DealType.lifetime,
  _ => DealType.monthly,
};

Grade gradeFrom(Object? v) => switch (v) {
  'outstanding' => Grade.outstanding,
  'good' => Grade.good,
  'requires_improvement' => Grade.requiresImprovement,
  'inadequate' => Grade.inadequate,
  _ => Grade.vetted,
};

Standing standingFrom(Object? v) => switch (v) {
  'trusted' => Standing.trusted,
  'long_standing' => Standing.longStanding,
  _ => Standing.member,
};

/// Seats still in the pool (not left, removed or cancelled).
bool _seatIsOpen(Object? status) => status == 'pledged' || status == 'active' || status == 'notice';

// CONTRACT GAP: vendors have no brand colour; the letter logo picks one
// from the vendor name so it is stable across screens.
const _brandPalette = [0xFF1D4ED8, 0xFF0F766E, 0xFF6941C6, 0xFFB54708, 0xFF027A48, 0xFFC11574, 0xFF155EEF, 0xFF344054];

int brandColorFor(String vendorName) {
  var h = 0;
  for (final c in vendorName.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return _brandPalette[h % _brandPalette.length];
}

/// `pool_members(p_pool_id)` rows -> the members still in the pool, oldest
/// first. CONTRACT GAP: no "started the pool" flag; the earliest seat is
/// taken as the starter.
List<PoolMember> poolMembersFrom(List<Object?> rows) {
  final open = rows.whereType<Map<Object?, Object?>>().map((r) => r.cast<String, Object?>()).where((r) {
    return _seatIsOpen(r['status']);
  }).toList()..sort((a, b) => _time(a['joined_at']).compareTo(_time(b['joined_at'])));
  return [
    for (final (i, r) in open.indexed)
      PoolMember(
        businessName: _str(r['business_name']),
        joinedAt: _time(r['joined_at']),
        isYou: _bool(r['is_mine']),
        startedPool: i == 0,
        standing: standingFrom(r['standing']),
      ),
  ];
}

/// "Aisha, Bright Dental" for the earliest seat in `pool_members`.
/// CONTRACT GAP: the starter's full name is not exposed, only first name.
String startedByFrom(List<Object?> rows) {
  final all = rows.whereType<Map<Object?, Object?>>().map((r) => r.cast<String, Object?>()).toList()
    ..sort((a, b) => _time(a['joined_at']).compareTo(_time(b['joined_at'])));
  if (all.isEmpty) return '';
  final first = all.first;
  final name = _str(first['first_name']);
  final business = _str(first['business_name']).replaceAll(RegExp(r'\s+Ltd$'), '');
  return [name, business].where((s) => s.isNotEmpty).join(', ');
}

/// Product facts read from `products` and `product_tiers` (named columns).
class ProductFacts {
  const ProductFacts({this.product, this.tiers = const []});

  /// A `products` row, or null when not visible (e.g. a paused product).
  final Json? product;

  /// `product_tiers` rows: `seats`, `price_minor`.
  final List<Json> tiers;
}

/// Columns read from `products` for the pool page.
const productColumns = [
  'id',
  'vendor_id',
  'summary',
  'term',
  'term_months',
  'notice_days',
  'price_after_minor',
  'start_at',
];

/// Columns read from `product_tiers`.
const productTierColumns = ['product_id', 'seats', 'price_minor'];

/// One `my_pools` row plus its `pool_members` rows and product facts.
MyPool myPoolFrom(Json row, {required List<Object?> members, ProductFacts facts = const ProductFacts()}) {
  final currency = _str(row['currency']).isEmpty ? 'GBP' : _str(row['currency']);
  final product = facts.product;
  final vendorName = _str(row['vendor_name']);
  final priceNow = _money(row['price_now_minor'], currency);
  final seatsNow = _int(row['seats_now']);

  final tiers = <int, Money>{
    for (final t in facts.tiers)
      if (t['seats'] is num && t['price_minor'] is num) _int(t['seats']): _money(t['price_minor'], currency),
  };
  if (tiers.isEmpty) {
    // Product tiers not visible: rebuild what my_pools tells us.
    tiers[seatsNow < 1 ? 1 : seatsNow] = priceNow;
    final next = row['next_tier'];
    if (next is Map && next['seats'] is num && next['price_minor'] is num) {
      tiers[_int(next['seats'])] = _money(next['price_minor'], currency);
    }
  }

  final termMonths = _intOrNull(product?['term_months']);
  final term = product?['term'] == 'fixed' && termMonths != null
      ? PoolTerm.fixed(termMonths)
      : const PoolTerm.rolling();
  final normal = _money(row['normal_price_minor'], currency);

  final deal = Deal(
    id: _str(row['product_id']),
    vendor: Vendor(
      // CONTRACT GAP: my_pools has no vendor_id; it comes from `products`.
      id: _str(product?['vendor_id']),
      name: vendorName,
      tagline: _str(product?['summary']).isEmpty ? _str(row['product_name']) : _str(product?['summary']),
      grade: gradeFrom(row['grade']),
      brandColor: brandColorFor(vendorName),
    ),
    // CONTRACT GAP: my_pools has no category name; no pool screen shows it.
    category: '',
    dealType: dealTypeFrom(row['deal_type']),
    normalPrice: normal,
    tierPrices: tiers,
    term: term,
    startAt: _intOrNull(row['start_at']) ?? _intOrNull(product?['start_at']) ?? 3,
    priceAfter: _moneyOrNull(product?['price_after_minor'], currency),
    noticeDays: _intOrNull(product?['notice_days']) ?? 30,
  );

  final memberList = poolMembersFrom(members);
  final seatStatus = seatStatusFrom(row['seat_status']);
  return MyPool(
    seatId: _str(row['seat_id']),
    seatStatus: seatStatus,
    pool: Pool(
      id: _str(row['pool_id']),
      deal: deal,
      number: _int(row['pool_number']),
      status: poolStatusFrom(row['pool_status']),
      members: memberList,
      startedBy: startedByFrom(members),
    ),
    priceNow: priceNow,
    shareSlug: _str(row['share_slug']),
    nextBillAt: parseTime(row['next_bill_at']),
    // CONTRACT GAP: my_pools has no left_at; leaves_at is the end date of
    // an ended seat.
    endedAt: seatStatus == SeatStatus.ended ? parseTime(row['leaves_at']) : null,
  );
}

MyPoolsSummary myPoolsSummaryFrom(Json j) {
  final currency = _str(j['currency']).isEmpty ? 'GBP' : _str(j['currency']);
  final next = j['next_payment'];
  return MyPoolsSummary(
    monthlyTotal: _money(j['monthly_total_minor'], currency),
    savedThisYear: _money(j['saved_this_year_minor'], currency),
    nextPayment: next is Map
        ? NextPayment(
            amount: _money(next['amount_minor'], currency),
            vendorName: _str(next['vendor_name']),
            dueAt: _time(next['due_at']),
          )
        : null,
  );
}

/// `pool_payments` rows, newest first. Only charges that were paid are
/// listed (the card shows the paid date); no card details are read.
List<PoolPayment> poolPaymentsFrom(List<Object?> rows) => [
  for (final r in rows.whereType<Map<Object?, Object?>>())
    if (parseTime(r['paid_at']) != null)
      PoolPayment(
        chargeId: _str(r['charge_id']),
        amount: _money(r['amount_minor'], _str(r['currency'])),
        paidAt: parseTime(r['paid_at'])!,
        invoiceNumber: r['invoice_number'] is String ? r['invoice_number']! as String : null,
      ),
];

JoinResult joinResultFrom(Json j) =>
    JoinResult(poolId: _str(j['pool_id']), seatsNow: _int(j['seats_now']), kickedOff: _bool(j['kicked_off']));

PoolOutlook poolOutlookFrom(Json j) {
  final currency = _str(j['currency']).isEmpty ? 'GBP' : _str(j['currency']);
  final leaver = j['leaver'];
  return PoolOutlook(
    priceNow: _money(j['price_now_minor'], currency),
    waitingCount: _int(j['waiting_count']),
    leaver: leaver is Map
        ? Leaver(businessName: _str(leaver['business_name']), leavesAt: _time(leaver['leaves_at']))
        : null,
    protectedUntil: parseTime(j['protected_until']),
    guaranteeUntil: parseTime(j['guarantee_until']),
    priceAfter: _moneyOrNull(j['price_after_minor'], currency),
  );
}

/// `leave_quote`. CONTRACT GAP: no normal price field; the last month is
/// charged at the normal price, so `last_month_minor` stands in for it.
LeaveQuote leaveQuoteFrom(Json j) {
  final currency = _str(j['currency']).isEmpty ? 'GBP' : _str(j['currency']);
  final last = _money(j['last_month_minor'], currency);
  return LeaveQuote(
    noticeDays: _int(j['notice_days']),
    leavesAt: _time(j['leaves_at']),
    lastMonth: last,
    normalPrice: last,
    committedUntil: parseTime(j['committed_until']),
  );
}

PoolComment poolCommentFrom(Json j) => PoolComment(
  id: _str(j['id']),
  parentId: j['parent_id'] is String ? j['parent_id']! as String : null,
  body: _str(j['body']),
  createdAt: _time(j['created_at']),
  authorFirstName: _str(j['author_first_name']),
  authorBusinessName: j['author_business_name'] is String ? j['author_business_name']! as String : null,
  authorStanding: j['author_standing'] == null ? null : standingFrom(j['author_standing']),
  isVendor: _bool(j['is_vendor']),
  isPoolr: _bool(j['is_poolr']),
  isQuestion: _bool(j['is_question']),
  answeredAt: parseTime(j['answered_at']),
  pinned: _bool(j['pinned']),
  likes: _int(j['likes']),
  likedByMe: _bool(j['liked_by_me']),
  isMine: _bool(j['is_mine']),
  deleted: _bool(j['deleted']),
);

/// One `pool_comments` page: the reply-time and the comments, newest first.
(int?, List<PoolComment>) poolCommentsPageFrom(Json j) => (
  _intOrNull(j['vendor_reply_hours']),
  [
    for (final c in (j['comments'] as List<Object?>? ?? const []).whereType<Map<Object?, Object?>>())
      poolCommentFrom(c.cast<String, Object?>()),
  ],
);
