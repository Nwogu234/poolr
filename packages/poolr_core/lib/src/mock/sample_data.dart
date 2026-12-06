import '../models/account.dart';
import '../models/deal.dart';
import '../models/money.dart';
import '../models/pool.dart';
import '../models/pool_preview.dart';
import '../models/vendor.dart';

/// Sample data copied from the locked UI boards. The names and prices are
/// examples only (spec section 1); they are never shipped to production.
abstract final class SampleData {
  static const gbp = 'GBP';

  static final payflow = Vendor(
    id: 'v_payflow',
    name: 'Payflow',
    tagline: 'Payroll for teams up to 50',
    grade: Grade.good,
    score: 74,
    brandColor: 0xFF0E1B3D,
    town: 'Leeds',
    companyNumber: '11873420',
    onPoolrSince: DateTime(2026, 3),
    lastInspected: DateTime(2026, 10),
    strengths: const ['Payroll runs on time, every time in 2026', '9 in 10 pool members renewed'],
    weaknesses: const ['Support replies can take a full day'],
  );

  static const shieldbox = Vendor(
    id: 'v_shieldbox',
    name: 'Shieldbox',
    tagline: 'Cyber security for small offices',
    grade: Grade.outstanding,
    score: 88,
    brandColor: 0xFFE8590C,
  );

  static const tidybooks = Vendor(
    id: 'v_tidybooks',
    name: 'Tidybooks',
    tagline: 'Bookkeeping and VAT returns',
    grade: Grade.vetted,
    brandColor: 0xFF6941C6,
  );

  static final payflowDeal = Deal(
    id: 'd_payflow',
    vendor: payflow,
    category: 'Payroll',
    dealType: DealType.monthly,
    normalPrice: const Money.whole(55, gbp),
    tierPrices: const {3: Money.whole(38, gbp), 4: Money.whole(34, gbp), 5: Money.whole(30, gbp)},
    term: const PoolTerm.fixed(12),
    priceAfter: const Money.whole(55, gbp),
    included: const [
      'Payroll for up to 50 staff',
      'Auto-enrolment pensions and HMRC filing',
      'Payslips app for your team',
      'UK phone and chat support, weekdays',
    ],
  );

  static final shieldboxDeal = const Deal(
    id: 'd_shieldbox',
    vendor: shieldbox,
    category: 'Cyber security',
    dealType: DealType.monthly,
    normalPrice: Money.whole(40, gbp),
    tierPrices: {3: Money.whole(28, gbp), 4: Money.whole(24, gbp), 5: Money.whole(20, gbp)},
  );

  static final tidybooksDeal = Deal(
    id: 'd_tidybooks',
    vendor: tidybooks,
    category: 'Accounting',
    dealType: DealType.lifetime,
    normalPrice: const Money.whole(18, gbp),
    tierPrices: const {3: Money.whole(290, gbp)},
    closesAt: DateTime(2026, 12, 12),
  );

  static final brightDental = PoolMember(
    businessName: 'Bright Dental Ltd',
    joinedAt: DateTime(2026, 12, 3),
    isYou: true,
    startedPool: true,
    standing: Standing.trusted,
  );

  static final payflowPool = Pool(
    id: 'p_payflow_1',
    deal: payflowDeal,
    number: 1,
    status: PoolStatus.forming,
    startedBy: 'Aisha Okafor, Bright Dental',
    members: [brightDental],
  );

  static final shieldboxPool = Pool(
    id: 'p_shieldbox_4',
    deal: shieldboxDeal,
    number: 4,
    status: PoolStatus.forming,
    startedBy: 'Harlow Physio',
    members: [
      for (final n in ['Harlow Physio Ltd', 'Kettle & Co', 'Northside Vets', 'Oak Lane Nursery'])
        PoolMember(businessName: n, joinedAt: DateTime(2026, 12, 1)),
    ],
  );

  static final tidybooksPool = Pool(
    id: 'p_tidybooks_1',
    deal: tidybooksDeal,
    number: 1,
    status: PoolStatus.forming,
    startedBy: 'Kettle & Co',
    members: [PoolMember(businessName: 'Kettle & Co', joinedAt: DateTime(2026, 12, 2))],
  );

  static const categories = ['All', 'Payroll', 'Accounting', 'Cyber security', 'Phones', 'HR'];

  static const ledgerly = Vendor(
    id: 'v_ledgerly',
    name: 'Ledgerly',
    tagline: 'Accounting for small firms',
    grade: Grade.outstanding,
    brandColor: 0xFF184CB1,
  );

  static const booksy = Vendor(
    id: 'v_booksy',
    name: 'Booksy Pro',
    tagline: 'Online booking for clinics and salons',
    grade: Grade.good,
    brandColor: 0xFF184CB1,
  );

  static const ledgerlyDeal = Deal(
    id: 'd_ledgerly',
    vendor: ledgerly,
    category: 'Accounting',
    dealType: DealType.monthly,
    normalPrice: Money.whole(30, gbp),
    tierPrices: {3: Money.whole(22, gbp), 4: Money.whole(20, gbp), 5: Money.whole(18, gbp)},
  );

  static const booksyDeal = Deal(
    id: 'd_booksy',
    vendor: booksy,
    category: 'Booking software',
    dealType: DealType.monthly,
    normalPrice: Money.whole(42, gbp),
    tierPrices: {3: Money.whole(31, gbp), 4: Money.whole(28, gbp), 5: Money.whole(25, gbp)},
  );

  /// Onboarding interests (board O5), in board order.
  static const interestCategories = [
    Category(id: 'c_payroll', slug: 'payroll', name: 'Payroll'),
    Category(id: 'c_accounting', slug: 'accounting', name: 'Accounting'),
    Category(id: 'c_phones', slug: 'business-phones', name: 'Business phones'),
    Category(id: 'c_booking', slug: 'booking-software', name: 'Booking software'),
    Category(id: 'c_insurance', slug: 'insurance', name: 'Insurance'),
    Category(id: 'c_card_machines', slug: 'card-machines', name: 'Card machines'),
    Category(id: 'c_hr', slug: 'hr-software', name: 'HR software'),
    Category(id: 'c_web', slug: 'website-and-email', name: 'Website and email'),
    Category(id: 'c_marketing', slug: 'marketing-tools', name: 'Marketing tools'),
    Category(id: 'c_energy', slug: 'energy', name: 'Energy'),
  ];

  static const harlowPhysio = CompanyMatch(
    name: 'Harlow Physio Ltd',
    companyNumber: '10293847',
    status: 'Active',
    locality: 'Leeds',
    postcode: 'LS6 2AB',
  );

  /// The invite link on board 1 (poolr.co.uk/p/payflow-bright-dental).
  static final payflowInvite = PoolPreview(
    shareSlug: 'payflow-bright-dental',
    deal: payflowDeal,
    poolNumber: 1,
    inviterName: 'Aisha Okafor',
    inviterBusiness: 'Bright Dental Ltd',
    inviterTown: 'Leeds',
    members: [PoolMember(businessName: 'Bright Dental Ltd', joinedAt: DateTime(2026, 12, 3), startedPool: true)],
  );
}
