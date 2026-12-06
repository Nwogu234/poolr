import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_ui/poolr_ui.dart';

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

  /// `product_tiers`: seats (3 to 5 on the board) to all-in price per seat per month.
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

  /// How many members in ten renew today ("If 9 in 10 members renew").
  final int renewalsInTen;
}

/// Payflow's deal from board V3. Replaced by the vendor's own product when
/// the portal is wired to Supabase.
final vendorDealProvider = Provider<VendorDeal>(
  (ref) => const VendorDeal(
    name: 'Payflow',
    summary: 'Payroll for teams up to 50',
    grade: StampGrade.good,
    currency: 'GBP',
    normalPriceMinor: 5500,
    tierPricesMinor: {3: 3800, 4: 3400, 5: 3000},
    startAt: 3,
    termMonths: 12,
    priceAfterMinor: 5500,
    noticeDays: 30,
    includes: ['Payroll for up to 50 staff', 'Pensions and HMRC filing', 'Payslips app', 'UK phone and chat support'],
    feeBps: 1000,
    outstandingFeeBps: 700,
    renewalsInTen: 9,
  ),
);
