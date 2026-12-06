import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_ui/poolr_ui.dart';

/// One listed vendor (contract `vendors`).
class ListedVendor {
  const ListedVendor({
    required this.name,
    required this.category,
    required this.countries,
    required this.grade,
    required this.score,
    required this.strikes,
    required this.feeBps,
  });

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

  String get feeLabel => '${feeBps ~/ 100}%';
}

/// Vendor slots in one category and country (contract `category_slots`,
/// changed with `set_category_slots`).
class CategorySlot {
  const CategorySlot({
    required this.categoryId,
    required this.category,
    required this.countryCode,
    required this.listed,
    required this.maxVendors,
    required this.waitlist,
  });

  final String categoryId;
  final String category;
  final String countryCode;
  final int listed;
  final int maxVendors;
  final int waitlist;
}

/// Demand for a category with no vendor yet (contract `demand_v`).
class DemandGap {
  const DemandGap({required this.category, this.countryCode, this.searches, this.memberPools, this.pledges});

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
/// (contract `demand_v`, connect-pool demand per vendor).
class ConnectDemand {
  const ConnectDemand({required this.vendor, required this.pools, required this.businesses, required this.invites});

  final String vendor;
  final int pools;
  final int businesses;
  final int invites;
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

/// Sample data from board A5 until the admin views are wired.
const sampleVendorsOverview = VendorsOverview(
  vendors: [
    ListedVendor(
      name: 'Payflow Ltd',
      category: 'Payroll',
      countries: ['UK'],
      grade: StampGrade.good,
      score: 74,
      strikes: 0,
      feeBps: 1000,
    ),
    ListedVendor(
      name: 'Ledgerly',
      category: 'Accounting',
      countries: ['UK', 'US'],
      grade: StampGrade.outstanding,
      score: 91,
      strikes: 0,
      feeBps: 700,
    ),
    ListedVendor(
      name: 'Clearbooks',
      category: 'Accounting',
      countries: ['UK'],
      grade: StampGrade.good,
      score: 66,
      strikes: 1,
      feeBps: 1000,
    ),
    ListedVendor(
      name: 'Nimbus HR',
      category: 'HR software',
      countries: ['UK'],
      grade: StampGrade.requiresImprovement,
      score: 52,
      strikes: 3,
      feeBps: 1200,
    ),
    ListedVendor(
      name: 'Brightline',
      category: 'Business phones',
      countries: ['UK'],
      grade: StampGrade.vetted,
      score: null,
      strikes: 0,
      feeBps: 1000,
    ),
  ],
  slotsCountry: 'UK',
  slots: [
    CategorySlot(
      categoryId: 'cat_payroll',
      category: 'Payroll',
      countryCode: 'UK',
      listed: 3,
      maxVendors: 3,
      waitlist: 4,
    ),
    CategorySlot(
      categoryId: 'cat_accounting',
      category: 'Accounting',
      countryCode: 'UK',
      listed: 3,
      maxVendors: 4,
      waitlist: 1,
    ),
    CategorySlot(
      categoryId: 'cat_phones',
      category: 'Business phones',
      countryCode: 'UK',
      listed: 2,
      maxVendors: 3,
      waitlist: 2,
    ),
  ],
  gaps: [
    DemandGap(category: 'Cyber insurance', searches: 38, memberPools: 2),
    DemandGap(category: 'EV fleet charging', searches: 21),
    DemandGap(category: 'Bookkeeping', countryCode: 'US', pledges: 17),
  ],
  connect: [
    ConnectDemand(vendor: 'Tallyroll', pools: 3, businesses: 11, invites: 8),
    ConnectDemand(vendor: 'Sumup Pro', pools: 2, businesses: 7, invites: 5),
    ConnectDemand(vendor: 'Fleetio', pools: 1, businesses: 4, invites: 3),
  ],
);

/// A5 data. Replaced by the `vendors`, `category_slots` and `demand_v`
/// reads when wiring lands.
final vendorsOverviewProvider = Provider<VendorsOverview>((ref) => sampleVendorsOverview);
