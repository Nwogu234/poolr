import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/admin_api.dart';
import '../../providers.dart';

/// One listed vendor (contract `admin_vendors`).
class ListedVendor {
  const ListedVendor({
    required this.id,
    required this.name,
    required this.category,
    required this.countries,
    required this.grade,
    required this.score,
    required this.strikes,
    required this.feeBps,
  });

  factory ListedVendor.fromJson(Map<String, Object?> j) {
    final countryCode = j['country_code'] as String?;
    final countries = [
      for (final c in (j['countries'] as List?)?.cast<String>() ?? [?countryCode]) displayCountryCode(c),
    ];
    return ListedVendor(
      id: j['id'] as String,
      name: j['name'] as String,
      category: j['category'] as String? ?? '',
      countries: countries,
      grade: gradeFromContract(j['grade'] as String?),
      score: (j['score'] as num?)?.toInt(),
      strikes: (j['strikes'] as num?)?.toInt() ?? 0,
      feeBps: (j['fee_bps'] as num).toInt(),
    );
  }

  final String id;
  final String name;
  final String category;

  /// Two-letter codes, e.g. ['UK', 'US'].
  final List<String> countries;
  final StampGrade grade;

  /// Latest inspection score; null before the first inspection.
  final int? score;
  final int strikes;

  /// Poolr's fee in basis points (1000 = 10%).
  final int feeBps;

  /// "10%", or "7.5%" for a fee between whole percents.
  String get feeLabel {
    if (feeBps % 100 == 0) return '${feeBps ~/ 100}%';
    final pct = (feeBps / 100).toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
    return '$pct%';
  }
}

/// The contract's `vendors.grade` values. A vendor approved but not yet
/// inspected is `vetted`.
StampGrade gradeFromContract(String? grade) => switch (grade) {
  'outstanding' => StampGrade.outstanding,
  'good' => StampGrade.good,
  'requires_improvement' => StampGrade.requiresImprovement,
  'inadequate' => StampGrade.inadequate,
  _ => StampGrade.vetted,
};

/// Vendor slots in one category and country (contract `admin_categories`;
/// changed with `set_category_slots` on Rules).
class CategorySlot {
  const CategorySlot({
    required this.categoryId,
    required this.category,
    required this.countryCode,
    required this.slotsUsed,
    required this.maxVendors,
    required this.waitlist,
  });

  factory CategorySlot.fromJson(Map<String, Object?> j) => CategorySlot(
    categoryId: j['id'] as String,
    category: j['name'] as String,
    countryCode: displayCountryCode(j['country_code'] as String? ?? ''),
    slotsUsed: (j['slots_used'] as num?)?.toInt() ?? 0,
    maxVendors: (j['max_vendors'] as num?)?.toInt() ?? 0,
    waitlist: (j['waitlist'] as num?)?.toInt() ?? 0,
  );

  final String categoryId;
  final String category;
  final String countryCode;
  final int slotsUsed;
  final int maxVendors;
  final int waitlist;
}

/// Demand for something with no vendor yet: a search with no results
/// (contract `unmet_demand.searches`).
class DemandGap {
  const DemandGap({required this.category, this.countryCode, this.searches, this.memberPools, this.pledges});

  /// One `unmet_demand.searches` row. `fixture_member_pools` is fixture-only
  /// (contract gap): the contract does not say how many member pools ask
  /// for the same thing.
  factory DemandGap.fromSearchJson(Map<String, Object?> j) => DemandGap(
    category: j['query'] as String,
    searches: (j['searches'] as num?)?.toInt(),
    memberPools: (j['fixture_member_pools'] as num?)?.toInt(),
  );

  /// One fixture-only `fixture_pledge_gaps` row (contract gap): pledges
  /// waiting for a category with no vendor in one country.
  factory DemandGap.fromPledgeJson(Map<String, Object?> j) => DemandGap(
    category: j['category'] as String,
    countryCode: j['country_code'] as String?,
    pledges: (j['pledges'] as num?)?.toInt(),
  );

  final String category;

  /// Set when the demand is in one country only ("Bookkeeping, US").
  final String? countryCode;
  final int? searches;
  final int? memberPools;
  final int? pledges;

  /// As the board shows it: "Cyber insurance · 38 searches, 2 member pools".
  String get label {
    final name = countryCode == null ? category : '$category, $countryCode';
    final figures = [
      if (searches != null) '$searches searches',
      if (memberPools != null) '$memberPools member pools',
      if (pledges != null) '$pledges pledges',
    ];
    return '$name · ${figures.join(', ')}';
  }
}

/// A vendor Pro members deal with outside Poolr through connect pools
/// (contract `connect_demand`).
class ConnectDemand {
  const ConnectDemand({
    required this.vendor,
    required this.vendorKey,
    required this.pools,
    required this.businesses,
    required this.invites,
    this.website,
  });

  factory ConnectDemand.fromJson(Map<String, Object?> j) => ConnectDemand(
    vendor: j['vendor_name'] as String,
    vendorKey: j['vendor_key'] as String? ?? '',
    pools: (j['pools'] as num?)?.toInt() ?? 0,
    businesses: (j['businesses'] as num?)?.toInt() ?? 0,
    invites: (j['invite_asks'] as num?)?.toInt() ?? 0,
    website: j['website'] as String?,
  );

  /// Typed by members: untrusted, shown as plain text only.
  final String vendor;
  final String vendorKey;
  final int pools;
  final int businesses;

  /// `invite_asks`.
  final int invites;

  /// Typed by members: untrusted. Never shown as a link.
  final String? website;
}

/// Everything on A5.
class VendorsOverview {
  const VendorsOverview({
    required this.vendors,
    required this.slotsCountry,
    required this.slots,
    required this.gaps,
    required this.connect,
  });

  final List<ListedVendor> vendors;
  final String slotsCountry;
  final List<CategorySlot> slots;
  final List<DemandGap> gaps;
  final List<ConnectDemand> connect;
}

/// A5's reads through the admin API.
class VendorsRepository {
  const VendorsRepository(this._api);

  final AdminApi _api;

  /// Listed (approved) vendors.
  Future<List<ListedVendor>> vendors({String? countryCode}) async {
    final res = await _api.rpc('admin_vendors', {'p_country_code': countryCode, 'p_status': 'approved'});
    return res.asMapList.map(ListedVendor.fromJson).toList();
  }

  Future<List<CategorySlot>> categories({String? countryCode}) async {
    final res = await _api.rpc('admin_categories', {'p_country_code': countryCode});
    return res.asMapList.map(CategorySlot.fromJson).toList();
  }

  /// Searches with no results over the last [days] days, then the
  /// fixture-only pledge gaps (contract gap).
  Future<List<DemandGap>> unmetDemand({String? countryCode, int days = 30}) async {
    final res = (await _api.rpc('unmet_demand', {'p_country_code': countryCode, 'p_days': days})).asMap;
    return [
      ...(res['searches'] as List? ?? const []).asMapList.map(DemandGap.fromSearchJson),
      ...(res['fixture_pledge_gaps'] as List? ?? const []).asMapList.map(DemandGap.fromPledgeJson),
    ];
  }

  Future<List<ConnectDemand>> connectDemand({String? countryCode}) async {
    final res = await _api.rpc('connect_demand', {'p_country_code': countryCode});
    return res.asMapList.map(ConnectDemand.fromJson).toList();
  }

  /// All four reads for [countryCode] (null = all countries).
  Future<VendorsOverview> overview({String? countryCode}) async {
    // Future.wait rethrows the first AdminApiException as it is (a record's
    // .wait would wrap it), so the page can word it.
    final res = await Future.wait<Object>([
      vendors(countryCode: countryCode),
      categories(countryCode: countryCode),
      unmetDemand(countryCode: countryCode),
      connectDemand(countryCode: countryCode),
    ]);
    return VendorsOverview(
      vendors: res[0] as List<ListedVendor>,
      slotsCountry: displayCountryCode(countryCode ?? 'GB'),
      slots: res[1] as List<CategorySlot>,
      gaps: res[2] as List<DemandGap>,
      connect: res[3] as List<ConnectDemand>,
    );
  }
}

final vendorsRepositoryProvider = Provider<VendorsRepository>((ref) => VendorsRepository(ref.watch(adminApiProvider)));

/// A5 data for the side menu's country filter. No automatic retry: the
/// page shows the error with "Try again".
final vendorsOverviewProvider = FutureProvider.autoDispose<VendorsOverview>((ref) {
  final country = ref.watch(countryFilterProvider);
  return ref.watch(vendorsRepositoryProvider).overview(countryCode: country?.dbCode);
}, retry: (_, _) => null);
