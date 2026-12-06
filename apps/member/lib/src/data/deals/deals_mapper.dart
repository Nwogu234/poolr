import 'package:poolr_core/poolr_core.dart';

/// Pure JSON -> model mapping for the Deals reads (`deals_v`, `products`,
/// `product_tiers`, `pools`, `categories`, `vendors`). Column names follow
/// docs/contract/data-model.md.

/// Columns read from `deals_v` (Deals tab, onboarding O7; readable signed out).
const dealsViewColumns = [
  'product_id',
  'name',
  'summary',
  'category_id',
  'kind',
  'deal_type',
  'term',
  'term_months',
  'start_at',
  'normal_price_minor',
  'currency',
  'vendor_id',
  'vendor_name',
  'vendor_logo_path',
  'grade',
  'score',
  'best_price_minor',
  'best_saving_pct',
  'forming_pool_id',
  'seats_now',
  'seats_to_start',
  'forming_pools',
];

/// Product fields the deal page needs that `deals_v` leaves out.
const productColumns = [
  'id',
  'vendor_id',
  'includes',
  'lifetime_terms',
  'notice_days',
  'ends_after_months',
  'price_after_minor',
];

const tierColumns = ['product_id', 'seats', 'price_minor'];

/// `pools` has a column grant: no `share_slug` or `created_by` for readers.
const poolColumns = ['id', 'product_id', 'number', 'status'];

const categoryColumns = ['id', 'name'];

/// Pools hold at most this many seats (`pool.max_seats` rule) when the
/// tiers don't say otherwise.
const defaultMaxSeats = 5;

/// `leave.notice_days` default, used when `products.notice_days` is null.
// CONTRACT GAP: rules defaults are not in deals_v/products; the app assumes 30.
const defaultNoticeDays = 30;

String? str(Object? v) => v is String ? v : null;

int? intOf(Object? v) => switch (v) {
  int i => i,
  num n => n.toInt(),
  String s => int.tryParse(s),
  _ => null,
};

DateTime? dateOf(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

Money money(Object? minor, String currency) => Money(intOf(minor) ?? 0, currency);

Grade gradeOf(Object? v) => switch (v) {
  'outstanding' => Grade.outstanding,
  'good' => Grade.good,
  'requires_improvement' => Grade.requiresImprovement,
  'inadequate' => Grade.inadequate,
  _ => Grade.vetted,
};

DealType dealTypeOf(Object? v) => switch (v) {
  'one_off' => DealType.oneOff,
  'lifetime' => DealType.lifetime,
  _ => DealType.monthly,
};

PoolStatus poolStatusOf(Object? v) => switch (v) {
  'live' => PoolStatus.live,
  'ended' => PoolStatus.ended,
  'closed' => PoolStatus.closed,
  'merged' => PoolStatus.merged,
  _ => PoolStatus.forming,
};

PoolTerm termOf(Object? term, Object? months) {
  final m = intOf(months);
  return term == 'fixed' && m != null ? PoolTerm.fixed(m) : const PoolTerm.rolling();
}

/// Tier prices keyed by seats from `[{seats, price_minor}]` rows.
Map<int, Money> tiersOf(Iterable<Map<String, Object?>> rows, String currency) => {
  for (final r in rows) ?intOf(r['seats']): money(r['price_minor'], currency),
};

/// `products.includes`: a list of lines. Non-string entries are skipped.
List<String> includesOf(Object? v) => v is List ? [for (final e in v) ?str(e)] : const [];

/// `products.lifetime_terms`: features, limits, updates, support (+ the
/// two lines the board shows). Null when the deal states nothing.
LifetimePromise? lifetimeOf(Object? v) {
  if (v is! Map || v.isEmpty) return null;
  String line(String key) => str(v[key]) ?? '';
  return LifetimePromise(
    features: line('features'),
    limits: line('limits'),
    updates: line('updates'),
    support: line('support'),
    // CONTRACT GAP: lifetime_terms names only features/limits/updates/support;
    // these two keys are read when present and otherwise shown empty.
    ifTheyClose: line('if_they_close'),
    notIncluded: line('not_included'),
  );
}

/// Letter-logo colours until a vendor uploads a logo.
// CONTRACT GAP: vendors have no brand colour; one is picked from the id.
const _brandPalette = [0xFF0E1B3D, 0xFFE8590C, 0xFF2B8A3E, 0xFF5F3DC4, 0xFF1971C2, 0xFFC2255C, 0xFF0B7285, 0xFF862E9C];

/// A stable colour for [vendorId] (same on every platform and run).
int brandColorFor(String vendorId) {
  var h = 0;
  for (final c in vendorId.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return _brandPalette[h % _brandPalette.length];
}

/// Public URL of a vendor logo in the `logos` bucket (public read), or
/// null. Only `vendor/...` paths on the configured https project URL are
/// accepted, so a stored path can never point the app somewhere else.
String? vendorLogoUrl(String? projectUrl, Object? path) {
  final p = str(path);
  if (projectUrl == null || !projectUrl.startsWith('https://') || p == null || p.isEmpty) return null;
  final segments = p.split('/');
  final safe =
      segments.length >= 3 &&
      segments.first == 'vendor' &&
      segments.every((s) => s.isNotEmpty && s != '.' && s != '..' && !s.contains(RegExp(r'[\\?#:]')));
  if (!safe) return null;
  final base = projectUrl.endsWith('/') ? projectUrl.substring(0, projectUrl.length - 1) : projectUrl;
  return '$base/storage/v1/object/public/logos/${segments.map(Uri.encodeComponent).join('/')}';
}

/// The vendor as a deal card shows it, from a `deals_v` row.
Vendor cardVendorOf(Map<String, Object?> row, {String? projectUrl}) {
  final id = str(row['vendor_id']) ?? '';
  return Vendor(
    id: id,
    name: str(row['vendor_name']) ?? '',
    // CONTRACT GAP: vendors have no tagline; the product summary stands in.
    tagline: str(row['summary']) ?? str(row['name']) ?? '',
    grade: gradeOf(row['grade']),
    score: intOf(row['score']),
    brandColor: brandColorFor(id),
    logoUrl: vendorLogoUrl(projectUrl, row['vendor_logo_path']),
  );
}

/// A [Deal] from its `deals_v` row, its `products` row (may be empty when
/// not readable) and its tier rows.
Deal dealOf({
  required Map<String, Object?> view,
  Map<String, Object?> product = const {},
  required Iterable<Map<String, Object?>> tiers,
  required Vendor vendor,
  String category = '',
}) {
  final currency = str(view['currency']) ?? 'GBP';
  final startAt = intOf(view['start_at']) ?? 3;
  var tierPrices = tiersOf(tiers, currency);
  if (tierPrices.isEmpty) {
    // No tier rows readable: fall back to the best price at the start number.
    tierPrices = {startAt: money(view['best_price_minor'] ?? view['normal_price_minor'], currency)};
  }
  final maxTier = tierPrices.keys.reduce((a, b) => a > b ? a : b);
  final priceAfter = intOf(product['price_after_minor']);
  return Deal(
    id: str(view['product_id']) ?? '',
    vendor: vendor,
    category: category,
    dealType: dealTypeOf(view['deal_type']),
    normalPrice: money(view['normal_price_minor'], currency),
    tierPrices: tierPrices,
    term: termOf(view['term'], view['term_months']),
    startAt: startAt,
    priceAfter: priceAfter == null ? null : Money(priceAfter, currency),
    // CONTRACT GAP: max seats is the `pool.max_seats` rule, not on deals_v;
    // the highest tier stands in (tiers go up to the maximum).
    maxSeats: maxTier >= startAt ? maxTier : defaultMaxSeats,
    noticeDays: intOf(product['notice_days']) ?? defaultNoticeDays,
    included: includesOf(product['includes']),
    // CONTRACT GAP: one-off/lifetime closing date is not in the contract;
    // null hides the "closes in" line.
    closesAt: null,
    lifetimePromise: lifetimeOf(product['lifetime_terms']),
  );
}

/// The pool a joiner goes into. Signed out (and for non-members) only the
/// seat count is visible, so members are anonymous placeholders.
// CONTRACT GAP: deals_v gives seats_now but not who is in or who started it.
Pool openPoolOf({required Deal deal, required Map<String, Object?> view, Map<String, Object?>? pool, int? number}) {
  final seats = intOf(view['seats_now']) ?? 0;
  return Pool(
    id: str(view['forming_pool_id']) ?? '',
    deal: deal,
    number: intOf(pool?['number']) ?? number ?? 1,
    status: poolStatusOf(pool?['status']),
    startedBy: '',
    members: [for (var i = 0; i < seats; i++) PoolMember(businessName: '', joinedAt: DateTime.utc(1970))],
  );
}
