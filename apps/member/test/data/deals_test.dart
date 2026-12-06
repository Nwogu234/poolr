import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/data/deals/deals_mapper.dart';
import 'package:poolr_member/src/data/deals/supabase_deals_repository.dart';
import 'package:poolr_member/src/data/deals/supabase_next_pool_repository.dart';
import 'package:poolr_member/src/data/deals/supabase_pool_preview_repository.dart';
import 'package:poolr_member/src/data/deals/supabase_vendor_repository.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

const _url = 'https://proj.supabase.co';
const _payflow = '11111111-0000-0000-0000-000000000001';
const _payflowVendor = '22222222-0000-0000-0000-000000000001';
const _shield = '11111111-0000-0000-0000-000000000002';
const _shieldVendor = '22222222-0000-0000-0000-000000000002';
const _payroll = '33333333-0000-0000-0000-000000000001';
const _cyber = '33333333-0000-0000-0000-000000000002';
const _biz = '44444444-0000-0000-0000-000000000001';

Map<String, Object?> _dealRow({
  required String id,
  required String vendorId,
  required String vendorName,
  required String categoryId,
  String? formingPool,
  int seats = 0,
  String grade = 'good',
  int? score = 74,
  String term = 'rolling',
  int? termMonths,
  String dealType = 'monthly',
  String? logo,
}) => {
  'product_id': id,
  'name': '$vendorName Pro',
  'summary': 'Summary of $vendorName',
  'category_id': categoryId,
  'kind': 'software',
  'deal_type': dealType,
  'term': term,
  'term_months': termMonths,
  'start_at': 3,
  'normal_price_minor': 3800,
  'currency': 'GBP',
  'vendor_id': vendorId,
  'vendor_name': vendorName,
  'vendor_logo_path': logo,
  'grade': grade,
  'score': score,
  'best_price_minor': 2200,
  'best_saving_pct': 42,
  'forming_pool_id': formingPool,
  'seats_now': seats,
  'seats_to_start': 3 - seats < 0 ? 0 : 3 - seats,
  'forming_pools': formingPool == null ? 0 : 1,
};

FakePoolrApi _catalogue() {
  final api = FakePoolrApi();
  api.table('deals_v', [
    _dealRow(
      id: _payflow,
      vendorId: _payflowVendor,
      vendorName: 'Payflow',
      categoryId: _payroll,
      formingPool: 'pool-pf-4',
      seats: 2,
      logo: 'vendor/$_payflowVendor/logo.png',
    ),
    _dealRow(
      id: _shield,
      vendorId: _shieldVendor,
      vendorName: 'Shieldbox',
      categoryId: _cyber,
      formingPool: 'pool-sb-4',
      seats: 1,
      grade: 'outstanding',
      score: 88,
      term: 'fixed',
      termMonths: 12,
    ),
  ]);
  api.table('products', [
    {
      'id': _payflow,
      'vendor_id': _payflowVendor,
      'name': 'Payflow Pro',
      'summary': 'Payroll for teams up to 50',
      'status': 'live',
      'includes': ['Payroll for up to 50 staff', 'HMRC filing', 42],
      'lifetime_terms': null,
      'notice_days': 30,
      'ends_after_months': null,
      'price_after_minor': null,
    },
    {
      'id': _shield,
      'vendor_id': _shieldVendor,
      'name': 'Shieldbox',
      'summary': 'Cyber security for small offices',
      'status': 'live',
      'includes': <Object?>[],
      'lifetime_terms': null,
      'notice_days': null,
      'ends_after_months': 12,
      'price_after_minor': 3000,
    },
  ]);
  api.table('product_tiers', [
    {'product_id': _payflow, 'seats': 3, 'price_minor': 2800},
    {'product_id': _payflow, 'seats': 4, 'price_minor': 2500},
    {'product_id': _payflow, 'seats': 5, 'price_minor': 2200},
    {'product_id': _shield, 'seats': 3, 'price_minor': 2600},
    {'product_id': _shield, 'seats': 5, 'price_minor': 2000},
  ]);
  api.table('pools', [
    {'id': 'pool-pf-4', 'product_id': _payflow, 'number': 4, 'status': 'forming'},
    {'id': 'pool-sb-4', 'product_id': _shield, 'number': 4, 'status': 'forming'},
  ]);
  api.table('categories', [
    {'id': _payroll, 'name': 'Payroll'},
    {'id': _cyber, 'name': 'Cyber security'},
  ]);
  api.table('vendors', [
    {
      'id': _payflowVendor,
      'business_name': 'Payflow Ltd',
      'trading_name': 'Payflow',
      'company_number': '12345678',
      'logo_path': 'vendor/$_payflowVendor/logo.png',
      'about': 'UK payroll software built for small teams.',
      'grade': 'good',
      'score': 74,
      'approved_at': '2026-03-02T09:00:00Z',
    },
    {
      'id': _shieldVendor,
      'business_name': 'Shieldbox Security Ltd',
      'trading_name': null,
      'company_number': '87654321',
      'logo_path': null,
      'about': null,
      'grade': 'vetted',
      'score': null,
      'approved_at': '2026-11-20T09:00:00Z',
    },
  ]);
  return api;
}

/// `inspection_report` as the contract returns it.
Map<String, Object?> _report() => {
  'vendor_id': _payflowVendor,
  'quarter': '2026-Q3',
  'published_at': '2026-10-14T10:00:00Z',
  'next_due': '2027-01-01',
  'score': 74,
  'grade': 'good',
  'summary': 'Reliable where it matters most.',
  'strengths': ['Payroll on time', 'Members renew'],
  'improvements': ['Slow support replies'],
  'report_md': '# Report',
  'areas': {
    'delivery': {'weight': 25, 'score': 23, 'evidence': 'All 186 payroll runs on time.'},
    'renewals': {'weight': 20, 'score': 15, 'evidence': '28 of 31 renewed.'},
    'responsiveness': {'weight': 15, 'score': 7, 'evidence': 'First reply 22 hours.'},
    'disputes': {'weight': 15, 'score': 5, 'evidence': '1 dispute, upheld.'},
  },
  'vendor_reply': 'We have hired two support staff.',
  'past': [
    {'quarter': '2026-Q2', 'grade': 'good', 'score': 70},
  ],
};

Map<String, Object?> _preview({bool signedIn = false}) => {
  'pool_id': 'pool-pf-4',
  'pool_number': 4,
  'status': 'forming',
  'seats_now': 2,
  'start_at': 3,
  'max_seats': 5,
  'member_count': 2,
  'price_now_minor': 2800,
  'product': {
    'id': _payflow,
    'name': 'Payflow Pro',
    'summary': 'Payroll for teams up to 50',
    'deal_type': 'monthly',
    'term': 'rolling',
    'term_months': null,
    'normal_price_minor': 3800,
    'currency': 'GBP',
    'includes': ['HMRC filing'],
    'lifetime_terms': null,
    'notice_days': 30,
    'ends_after_months': null,
    'price_after_minor': null,
  },
  'tiers': [
    {'seats': 3, 'price_minor': 2800},
    {'seats': 5, 'price_minor': 2200},
  ],
  'inviter': {
    'first_name': 'Aisha',
    'full_name': signedIn ? 'Aisha Okafor' : null,
    'initials': 'BD',
    'business_name': 'Bright Dental Ltd',
    'town': 'Leeds',
  },
  'members': [
    {
      'business_name': signedIn ? 'Bright Dental Ltd' : null,
      'business_initials': 'BD',
      'joined_at': '2026-12-01T10:00:00Z',
    },
    {
      'business_name': signedIn ? 'Harlow Physio' : null,
      'business_initials': 'HP',
      'joined_at': '2026-12-02T10:00:00Z',
    },
  ],
  'vendor': {
    'id': _payflowVendor,
    'name': 'Payflow',
    'logo_path': 'vendor/$_payflowVendor/logo.png',
    'about': 'UK payroll software.',
    'grade': 'good',
    'score': 74,
  },
};

void main() {
  group('SupabaseDealsRepository', () {
    test('fillingNow reads deals_v, products, tiers, forming pools and categories by named columns', () async {
      final api = _catalogue();
      final repo = SupabaseDealsRepository(api, projectUrl: _url);

      final listings = await repo.fillingNow();

      final selects = {for (final c in api.calls.where((c) => c.$1 == 'select')) c.$2: c.$3};
      expect(selects.keys, containsAll(['deals_v', 'products', 'product_tiers', 'pools', 'categories']));
      expect(selects['deals_v']!['columns'], [
        'product_id', 'name', 'summary', 'category_id', 'kind', 'deal_type', 'term', 'term_months', 'start_at', //
        'normal_price_minor', 'currency', 'vendor_id', 'vendor_name', 'vendor_logo_path', 'grade', 'score',
        'best_price_minor', 'best_saving_pct', 'forming_pool_id', 'seats_now', 'seats_to_start', 'forming_pools',
      ]);
      expect(selects['pools'], {
        'columns': ['id', 'product_id', 'number', 'status'],
        'status': 'forming',
      });
      expect(selects['product_tiers']!['columns'], ['product_id', 'seats', 'price_minor']);
      expect(selects['categories']!['columns'], ['id', 'name']);
      for (final s in selects.values) {
        expect(s['columns'], isNot(contains('*')));
      }

      expect(listings, hasLength(2));
      final pf = listings.first;
      final d = pf.deal;
      expect(d.id, _payflow);
      expect(d.category, 'Payroll');
      expect(d.dealType, DealType.monthly);
      expect(d.term.isRolling, isTrue);
      expect(d.normalPrice, const Money(3800, 'GBP'));
      expect(d.tierPrices, {3: const Money(2800, 'GBP'), 4: const Money(2500, 'GBP'), 5: const Money(2200, 'GBP')});
      expect(d.startPrice, const Money(2800, 'GBP'));
      expect(d.bestPrice, const Money(2200, 'GBP'));
      expect(d.startAt, 3);
      expect(d.maxSeats, 5);
      expect(d.noticeDays, 30);
      expect(d.included, ['Payroll for up to 50 staff', 'HMRC filing']);
      expect(d.closesAt, isNull);
      expect(d.vendor.id, _payflowVendor);
      expect(d.vendor.name, 'Payflow');
      expect(d.vendor.tagline, 'Summary of Payflow');
      expect(d.vendor.grade, Grade.good);
      expect(d.vendor.score, 74);
      expect(d.vendor.brandColor, brandColorFor(_payflowVendor));
      expect(d.vendor.logoUrl, '$_url/storage/v1/object/public/logos/vendor/$_payflowVendor/logo.png');
      expect(pf.openPool.id, 'pool-pf-4');
      expect(pf.openPool.number, 4);
      expect(pf.openPool.status, PoolStatus.forming);
      expect(pf.openPool.joined, 2);
      expect(pf.openPool.toStart, 1);
      expect(pf.fullPoolNumber, isNull);

      final sb = listings.last.deal;
      expect(sb.term.months, 12);
      expect(sb.noticeDays, defaultNoticeDays);
      expect(sb.priceAfter, const Money(3000, 'GBP'));
      expect(sb.vendor.grade, Grade.outstanding);
      expect(sb.vendor.logoUrl, isNull);
    });

    test('fillingNow filters by category id; an unknown category is empty', () async {
      final api = _catalogue();
      final repo = SupabaseDealsRepository(api);

      final cyber = await repo.fillingNow(category: 'Cyber security');
      expect(cyber.single.deal.id, _shield);
      final dealsCall = api.calls.lastWhere((c) => c.$2 == 'deals_v');
      expect(dealsCall.$3['category_id'], _cyber);

      expect(await repo.fillingNow(category: 'Nope'), isEmpty);
      expect((await repo.fillingNow(category: 'All')).length, 2);
    });

    test('categories puts All first, then names from categories', () async {
      final repo = SupabaseDealsRepository(_catalogue());
      expect(await repo.categories(), ['All', 'Cyber security', 'Payroll']);
    });

    test('listing filters every read to the product and fills the full vendor', () async {
      final api = _catalogue();
      final repo = SupabaseDealsRepository(api, vendors: SupabaseVendorRepository(api), projectUrl: _url);
      api.onRpc('inspection_report', (_) => _report());

      final l = await repo.listing(_payflow);

      expect(api.calls.firstWhere((c) => c.$2 == 'deals_v').$3['product_id'], _payflow);
      expect(api.calls.firstWhere((c) => c.$2 == 'products').$3['id'], _payflow);
      expect(api.calls.firstWhere((c) => c.$2 == 'product_tiers').$3['product_id'], _payflow);
      expect(api.calls.firstWhere((c) => c.$2 == 'pools').$3['product_id'], _payflow);
      expect(l.deal.vendor.legalName, 'Payflow Ltd');
      expect(l.deal.vendor.strengths, ['Payroll on time', 'Members renew']);
      expect(l.openPool.deal, same(l.deal));
      expect(l.openPool.number, 4);
    });

    test('listing of a missing deal throws StateError', () async {
      final repo = SupabaseDealsRepository(_catalogue());
      expect(repo.listing('missing'), throwsStateError);
    });

    test('forInterests picks one deal per interest, at most 3', () async {
      final repo = SupabaseDealsRepository(_catalogue());
      final picked = await repo.forInterests({'Payroll', 'Cyber security', 'HR'});
      expect(picked.map((l) => l.deal.category), ['Payroll', 'Cyber security']);
      expect(await repo.forInterests({}), isEmpty);
    });

    test('backend error codes pass through as PoolrRpcException', () async {
      final api = _FailingSelect('RATE_LIMITED');
      expect(
        SupabaseDealsRepository(api).fillingNow(),
        throwsA(isA<PoolrRpcException>().having((e) => e.code, 'code', 'RATE_LIMITED')),
      );
    });
  });

  group('vendorLogoUrl', () {
    test('builds public logos URLs only for safe vendor paths on https', () {
      expect(
        vendorLogoUrl(_url, 'vendor/abc/my logo.png'),
        '$_url/storage/v1/object/public/logos/vendor/abc/my%20logo.png',
      );
      expect(vendorLogoUrl('$_url/', 'vendor/abc/l.png'), '$_url/storage/v1/object/public/logos/vendor/abc/l.png');
      expect(vendorLogoUrl(_url, 'vendor/../evidence/x.png'), isNull);
      expect(vendorLogoUrl(_url, 'business/abc/l.png'), isNull);
      expect(vendorLogoUrl(_url, 'vendor/abc/https://evil.example/x.png'), isNull);
      expect(vendorLogoUrl(_url, '/vendor/abc/l.png'), isNull);
      expect(vendorLogoUrl('http://proj.supabase.co', 'vendor/abc/l.png'), isNull);
      expect(vendorLogoUrl(null, 'vendor/abc/l.png'), isNull);
      expect(vendorLogoUrl(_url, null), isNull);
    });
  });

  group('SupabaseVendorRepository', () {
    test('vendor maps the profile and the latest report', () async {
      final api = _catalogue();
      api.onRpc('inspection_report', (_) => _report());
      final repo = SupabaseVendorRepository(api, projectUrl: _url);

      final v = await repo.vendor(_payflowVendor);

      final vendorsCall = api.calls.firstWhere((c) => c.$2 == 'vendors');
      expect(vendorsCall.$3, {
        'columns': [
          'id', 'business_name', 'trading_name', 'company_number', 'logo_path', 'about', 'grade', 'score', //
          'approved_at',
        ],
        'id': _payflowVendor,
      });
      final productsCall = api.calls.firstWhere((c) => c.$2 == 'products');
      expect(productsCall.$3, {
        'columns': ['id', 'name', 'summary', 'status'],
        'vendor_id': _payflowVendor,
        'status': 'live',
      });
      expect(api.calls.singleWhere((c) => c.$1 == 'rpc').$3, {'p_vendor_id': _payflowVendor});

      expect(v.id, _payflowVendor);
      expect(v.name, 'Payflow');
      expect(v.legalName, 'Payflow Ltd');
      expect(v.tagline, 'Payroll for teams up to 50');
      expect(v.grade, Grade.good);
      expect(v.isInspected, isTrue);
      expect(v.score, 74);
      expect(v.companyNumber, '12345678');
      expect(v.town, isNull);
      expect(v.about, 'UK payroll software built for small teams.');
      expect(v.onPoolrSince, DateTime.utc(2026, 3, 2, 9));
      expect(v.lastInspected, DateTime.utc(2026, 10, 14, 10));
      expect(v.firstInspectionDue, isNull);
      expect(v.strengths, ['Payroll on time', 'Members renew']);
      expect(v.weaknesses, ['Slow support replies']);
      expect(v.doesWell, ['Payroll on time', 'Members renew']);
      expect(v.needsWork, ['Slow support replies']);
      expect(v.reviewCount, 0);
      expect(v.featuredReview, isNull);
      expect(v.logoUrl, '$_url/storage/v1/object/public/logos/vendor/$_payflowVendor/logo.png');
    });

    test('a vetted vendor has no report call and a first inspection due', () async {
      final api = _catalogue();
      final v = await SupabaseVendorRepository(api).vendor(_shieldVendor);
      expect(api.calls.where((c) => c.$1 == 'rpc'), isEmpty);
      expect(v.name, 'Shieldbox Security Ltd');
      expect(v.isInspected, isFalse);
      expect(v.firstInspectionDue, DateTime.utc(2027, 2, 20));
      expect(v.lastInspected, isNull);
    });

    test('a missing vendor throws StateError', () async {
      expect(SupabaseVendorRepository(_catalogue()).vendor('missing'), throwsStateError);
    });

    test('latestReport maps quarter, areas, grades and the vendor reply', () async {
      final api = _catalogue();
      api.onRpc('inspection_report', (_) => _report());

      final r = (await SupabaseVendorRepository(api).latestReport(_payflowVendor))!;

      expect(api.calls.firstWhere((c) => c.$1 == 'rpc').$2, 'inspection_report');
      expect(api.calls.firstWhere((c) => c.$1 == 'rpc').$3, {'p_vendor_id': _payflowVendor});
      expect(r.vendorId, _payflowVendor);
      expect(r.vendorName, 'Payflow Ltd');
      expect(r.quarter, 3);
      expect(r.year, 2026);
      expect(r.inspectedOn, DateTime.utc(2026, 10, 14, 10));
      expect(r.nextDue, DateTime.utc(2027));
      expect(r.grade, Grade.good);
      expect(r.score, 74);
      expect(r.summary, 'Reliable where it matters most.');
      expect(r.didRight.map((a) => (a.name, a.grade, a.finding)), [
        ('Delivery', Grade.outstanding, 'All 186 payroll runs on time.'),
        ('Keeping customers', Grade.good, '28 of 31 renewed.'),
      ]);
      expect(r.fellShort.map((a) => (a.name, a.grade)), [
        ('Support', Grade.requiresImprovement),
        ('Disputes', Grade.inadequate),
      ]);
      expect(r.vendorResponse, 'We have hired two support staff.');
    });

    test('latestReport is null on NOT_FOUND and rethrows other codes', () async {
      final api = _catalogue()..failRpc('inspection_report', 'NOT_FOUND');
      expect(await SupabaseVendorRepository(api).latestReport(_payflowVendor), isNull);

      api.failRpc('inspection_report', 'RATE_LIMITED');
      expect(
        SupabaseVendorRepository(api).latestReport(_payflowVendor),
        throwsA(isA<PoolrRpcException>().having((e) => e.code, 'code', 'RATE_LIMITED')),
      );
    });

    test('featuredDealId is the vendor live product, or null', () async {
      final repo = SupabaseVendorRepository(_catalogue());
      expect(await repo.featuredDealId(_payflowVendor), _payflow);
      expect(await repo.featuredDealId('none'), isNull);
    });
  });

  group('SupabasePoolPreviewRepository', () {
    test('signed out: pool_preview maps deal, inviter first name, initials and count', () async {
      final api = FakePoolrApi()..onRpc('pool_preview', (_) => _preview());

      final p = await SupabasePoolPreviewRepository(api, projectUrl: _url).preview('slug-abc');

      expect(api.calls.single.$1, 'rpc');
      expect(api.calls.single.$2, 'pool_preview');
      expect(api.calls.single.$3, {'p_share_slug': 'slug-abc'});
      expect(p.shareSlug, 'slug-abc');
      expect(p.poolNumber, 4);
      expect(p.inviterName, isNull);
      expect(p.inviterFirstName, 'Aisha');
      expect(p.inviterLabel, 'Aisha');
      expect(p.inviterInitials, 'BD');
      expect(p.inviterBusiness, 'Bright Dental Ltd');
      expect(p.inviterTown, 'Leeds');
      expect(p.memberCount, 2);
      expect(p.seatsNow, 2);
      expect(p.memberInitials, ['BD', 'HP']);
      expect(p.moreAfterYou, 0);
      final d = p.deal;
      expect(d.id, _payflow);
      expect(d.startAt, 3);
      expect(d.maxSeats, 5);
      expect(d.normalPrice, const Money(3800, 'GBP'));
      expect(d.tierPrices, {3: const Money(2800, 'GBP'), 5: const Money(2200, 'GBP')});
      expect(d.term.isRolling, isTrue);
      expect(d.noticeDays, 30);
      expect(d.included, ['HMRC filing']);
      expect(d.vendor.name, 'Payflow');
      expect(d.vendor.grade, Grade.good);
      expect(d.vendor.score, 74);
      expect(d.vendor.about, 'UK payroll software.');
      expect(d.vendor.tagline, 'Payroll for teams up to 50');
      expect(d.vendor.logoUrl, '$_url/storage/v1/object/public/logos/vendor/$_payflowVendor/logo.png');
    });

    test('signed in: the inviter full name comes through', () async {
      final api = FakePoolrApi()..onRpc('pool_preview', (_) => _preview(signedIn: true));
      final p = await SupabasePoolPreviewRepository(api).preview('slug-abc');
      expect(p.inviterName, 'Aisha Okafor');
    });

    test('NOT_FOUND and PRODUCT_NOT_LIVE throw StateError; other codes pass through', () async {
      final api = FakePoolrApi()..failRpc('pool_preview', 'NOT_FOUND');
      final repo = SupabasePoolPreviewRepository(api);
      expect(repo.preview('x'), throwsStateError);
      api.failRpc('pool_preview', 'PRODUCT_NOT_LIVE');
      expect(repo.preview('x'), throwsStateError);
      api.failRpc('pool_preview', 'RATE_LIMITED');
      expect(repo.preview('x'), throwsA(isA<PoolrRpcException>()));
    });
  });

  group('SupabaseNextPoolRepository', () {
    SupabaseNextPoolRepository repoFor(FakePoolrApi api, {String? biz = _biz}) =>
        SupabaseNextPoolRepository(api, deals: SupabaseDealsRepository(api), businessId: () => biz);

    test('offers the pool before the forming one as full, with the waitlist row', () async {
      final api = _catalogue()
        ..table('seat_waitlist', [
          {'product_id': _shield, 'business_id': _biz},
        ]);

      final offer = (await repoFor(api).nextPool(_shield))!;

      final waitCall = api.calls.firstWhere((c) => c.$2 == 'seat_waitlist');
      expect(waitCall.$3, {
        'columns': ['product_id', 'business_id'],
        'product_id': _shield,
        'business_id': _biz,
      });
      expect(offer.deal.id, _shield);
      expect(offer.full.number, 3);
      expect(offer.full.seats, 5);
      expect(offer.full.price, const Money(2000, 'GBP'));
      expect(offer.openPool.number, 4);
      expect(offer.openPool.joined, 1);
      expect(offer.waiting, isTrue);

      final notWaiting = (await repoFor(api).nextPool(_payflow))!;
      expect(notWaiting.waiting, isFalse);
    });

    test('null when the forming pool is Pool 1; signed out skips the waitlist read', () async {
      final api = _catalogue()
        ..table('pools', [
          {'id': 'pool-pf-4', 'product_id': _payflow, 'number': 1, 'status': 'forming'},
        ]);
      expect(await repoFor(api, biz: null).nextPool(_payflow), isNull);
      expect(api.calls.where((c) => c.$2 == 'seat_waitlist'), isEmpty);
    });

    test('joinWaitlist sends product and business, returns position', () async {
      final api = FakePoolrApi()..onRpc('join_waitlist', (_) => {'position': 2});
      expect(await repoFor(api).joinWaitlist(_shield), 2);
      expect(api.calls.single.$2, 'join_waitlist');
      expect(api.calls.single.$3, {'p_product_id': _shield, 'p_business_id': _biz});
    });

    test('joinWaitlist errors carry the code as the message', () async {
      final api = FakePoolrApi()..failRpc('join_waitlist', 'NOT_ALLOWED');
      expect(
        repoFor(api).joinWaitlist(_shield),
        throwsA(isA<StateError>().having((e) => e.message, 'message', 'NOT_ALLOWED')),
      );
      expect(
        repoFor(FakePoolrApi(), biz: null).joinWaitlist(_shield),
        throwsA(isA<StateError>().having((e) => e.message, 'message', 'NOT_SIGNED_IN')),
      );
    });
  });
}

class _FailingSelect extends FakePoolrApi {
  _FailingSelect(this.code);

  final String code;

  @override
  Future<List<Map<String, Object?>>> select(
    String table, {
    required List<String> columns,
    Map<String, Object?> eq = const {},
    String? orderBy,
    bool descending = false,
    int? limit,
  }) async => throw PoolrRpcException(code);
}
