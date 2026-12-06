import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/backend.dart';
import 'deal_repository.dart';

/// The vendor's deal as board V3 shows it: one product with its prices per
/// pool size (`products` + `product_tiers`) and the vendor's fee
/// (`vendor_terms.fee_bps`).
class VendorDeal {
  const VendorDeal({
    required this.name,
    required this.summary,
    required this.grade,
    required this.currency,
    required this.normalPriceMinor,
    required this.tierPricesMinor,
    required this.startAt,
    required this.termMonths,
    required this.priceAfterMinor,
    required this.noticeDays,
    required this.includes,
    required this.feeBps,
    required this.outstandingFeeBps,
    required this.renewalsInTen,
  });

  /// Product name as members see it ("Payflow").
  final String name;

  /// One-line summary under the name ("Payroll for teams up to 50").
  final String summary;

  /// The vendor's current Stamp of Trust grade.
  final StampGrade grade;
  final String currency;

  /// `normal_price_minor`: the vendor's usual price outside Poolr.
  final int normalPriceMinor;

  /// `product_tiers`: seats (2 to 5; the board has fields for 3 to 5) to
  /// all-in price per seat per month.
  final Map<int, int> tierPricesMinor;

  /// `start_at`: how many businesses must join before a pool starts (2 to 5).
  final int startAt;

  /// `term_months` and `price_after_minor` ("12 months, then £55").
  final int termMonths;
  final int priceAfterMinor;

  /// `notice_days` ("30 days, or free if seat taken").
  final int noticeDays;

  /// `includes`: what the price covers.
  final List<String> includes;

  /// `vendor_terms.fee_bps` at the vendor's grade (1000 = 10%).
  final int feeBps;

  /// The fee at Outstanding (700 = 7%).
  final int outstandingFeeBps;

  /// How many members in ten renew today ("If 9 in 10 members renew"),
  /// from `vendor_dashboard().renewals.pct`. Null when nobody could renew
  /// yet.
  final int? renewalsInTen;
}

/// The deal the page edits, with what `save_product` needs sent back
/// unchanged (it rewrites every product field and the regions).
class DealRecord {
  const DealRecord({required this.productId, required this.deal, required this.product, required this.regions});

  final String productId;
  final VendorDeal deal;

  /// The stored `products` fields the page doesn't edit (kind, term,
  /// description and so on), as read.
  final Map<String, Object?> product;

  /// `product_regions.country_code`.
  final List<String> regions;
}

/// The signed-in vendor's deal (their first product), or null when they
/// have none yet.
final vendorDealProvider = FutureProvider<DealRecord?>((ref) async {
  final vendorId = ref.watch(currentVendorProvider.select((v) => v?.vendorId));
  if (vendorId == null) return null;
  return ref.watch(dealRepositoryProvider).load(vendorId);
});
