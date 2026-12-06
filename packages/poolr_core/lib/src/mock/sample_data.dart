import '../models/account.dart';
import '../models/comment.dart';
import '../models/connect.dart';
import '../models/deal.dart';
import '../models/inbox.dart';
import '../models/inspection.dart';
import '../models/money.dart';
import '../models/my_pools.dart';
import '../models/pool.dart';
import '../models/pool_outlook.dart';
import '../models/pool_preview.dart';
import '../models/vendor.dart';
import '../models/wallet.dart';

/// Sample data copied from the locked UI boards. The names and prices are
/// examples only (spec section 1); they are never shipped to production.
abstract final class SampleData {
  static const gbp = 'GBP';

  static final payflow = Vendor(
    id: 'v_payflow',
    name: 'Payflow',
    legalName: 'Payflow Ltd',
    tagline: 'Payroll for teams up to 50',
    grade: Grade.good,
    score: 74,
    brandColor: 0xFF0E1B3D,
    town: 'Leeds',
    companyNumber: '12345678',
    about: 'UK payroll software built for small teams.',
    onPoolrSince: DateTime(2026, 3),
    lastInspected: DateTime(2026, 10),
    strengths: const ['Payroll runs on time, every time in 2026', '9 in 10 pool members renewed'],
    weaknesses: const ['Support replies can take a full day'],
    doesWell: const ['Payroll on time', 'Members renew', 'Clear pricing'],
    needsWork: const ['Slow support replies', 'Setup takes a week'],
    reviewCount: 31,
    featuredReview: const VendorReview(
      quote: 'Payroll just happens now. Support was slow the one time I needed them, but they sorted it.',
      reviewer: 'Hair salon, Leeds',
    ),
  );

  static const shieldbox = Vendor(
    id: 'v_shieldbox',
    name: 'Shieldbox',
    tagline: 'Cyber security for small offices',
    grade: Grade.outstanding,
    score: 88,
    brandColor: 0xFFE8590C,
  );

  static final tidybooks = Vendor(
    id: 'v_tidybooks',
    name: 'Tidybooks',
    tagline: 'Bookkeeping and VAT returns',
    grade: Grade.vetted,
    brandColor: 0xFF6941C6,
    firstInspectionDue: DateTime(2027, 2),
  );

  static final clearcall = Vendor(
    id: 'v_clearcall',
    name: 'Clearcall',
    legalName: 'Clearcall Ltd',
    tagline: 'Business phone system for small teams',
    grade: Grade.vetted,
    brandColor: 0xFF0F766E,
    town: 'Bristol',
    companyNumber: '11223344',
    about: 'Business phone system for small teams.',
    onPoolrSince: DateTime(2026, 12),
    firstInspectionDue: DateTime(2027, 3),
  );

  static final clearcallDeal = Deal(
    id: 'd_clearcall',
    vendor: clearcall,
    category: 'Business phones',
    dealType: DealType.monthly,
    normalPrice: const Money.whole(52, gbp),
    tierPrices: const {3: Money.whole(46, gbp), 4: Money.whole(42, gbp), 5: Money.whole(38, gbp)},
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
    lifetimePromise: const LifetimePromise(
      features: 'Bookkeeping, bank feeds, Making Tax Digital VAT returns, invoices',
      limits: '1 company, 2 users, up to 500 transactions a month',
      updates: "All updates to these features, for as long as Tidybooks runs. New paid add-ons aren't included.",
      support: 'Email support, reply within 1 working day',
      ifTheyClose: "90 days' notice and a full export of your data",
      notIncluded: 'Payroll, extra companies, phone support',
    ),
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
    inviterInitials: 'BD',
    inviterFirstName: 'Aisha',
    inviterBusiness: 'Bright Dental Ltd',
    inviterTown: 'Leeds',
    memberCount: 1,
    memberInitials: const ['BD'],
  );

  /// Payflow's Q3 2026 report (board 5).
  static final payflowReport = InspectionReport(
    vendorId: 'v_payflow',
    vendorName: 'Payflow Ltd',
    quarter: 3,
    year: 2026,
    inspectedOn: DateTime(2026, 10, 14),
    nextDue: DateTime(2027, 1),
    grade: Grade.good,
    score: 74,
    summary:
        'Payflow is reliable where it matters most: every payroll ran on time this quarter and most members '
        'renewed. Support is the weak spot, with slow replies at month end.',
    didRight: const [
      InspectionArea(
        name: 'Delivery',
        grade: Grade.outstanding,
        finding: 'All 186 payroll runs for pool members went out on time. No missed HMRC deadlines.',
      ),
      InspectionArea(
        name: 'Keeping customers',
        grade: Grade.good,
        finding: '28 of 31 pool members renewed. Two who left said they had grown past 50 staff.',
      ),
      InspectionArea(
        name: 'Honest pricing',
        grade: Grade.good,
        finding: 'No price changes or extra charges outside the agreed terms.',
      ),
    ],
    fellShort: const [
      InspectionArea(
        name: 'Support',
        grade: Grade.requiresImprovement,
        finding: 'Average first reply was 22 hours, rising to 2 days in the last week of each month.',
      ),
      InspectionArea(
        name: 'Disputes',
        grade: Grade.good,
        finding: "1 dispute this quarter, settled in the member's favour within 5 days.",
      ),
    ],
    vendorResponse: "We've hired two more support staff for month end and will report reply times to Poolr weekly.",
  );

  /// Inbox messages (board 2b), relative to 6 December 2026, 7pm.
  static final inbox = [
    InboxItem(
      id: 'n1',
      kind: InboxKind.cardExpiring,
      title: 'Your card ·· 8810 expires in February',
      detail: 'Update it before your Clearcall payment',
      at: DateTime(2026, 12, 6, 9),
      needsAction: true,
    ),
    InboxItem(
      id: 'n2',
      kind: InboxKind.memberJoined,
      title: 'Harlow Physio joined your Payflow pool',
      detail: '1 more and it starts',
      at: DateTime(2026, 12, 6, 17),
      subjectId: 'p_payflow_1',
    ),
    InboxItem(
      id: 'n3',
      kind: InboxKind.comment,
      title: 'New comment in your Payflow pool',
      detail: '"Asked my accountant…"',
      at: DateTime(2026, 12, 6, 16),
      subjectId: 'p_payflow_1',
    ),
    InboxItem(
      id: 'n4',
      kind: InboxKind.priceDrop,
      title: 'Shieldbox price dropped to £24',
      detail: 'A 4th business joined · from your next bill',
      at: DateTime(2026, 12, 5, 11),
      subjectId: 'p_shieldbox_4',
    ),
    InboxItem(
      id: 'n5',
      kind: InboxKind.report,
      title: "Payflow's new inspection report is out",
      detail: 'Still Good · support needs work',
      at: DateTime(2026, 12, 4, 10),
      subjectId: 'v_payflow',
    ),
    InboxItem(
      id: 'n6',
      kind: InboxKind.disputeUpdate,
      title: 'Clearcall replied to your problem',
      detail: 'Poolr will decide by 9 December',
      at: DateTime(2026, 12, 3, 15),
    ),
    InboxItem(
      id: 'n7',
      kind: InboxKind.paymentReminder,
      title: '£24 to Shieldbox on 12 December',
      detail: 'Reminder · 3 days before every payment',
      at: DateTime(2026, 12, 2, 9),
    ),
  ];

  // ---- My Pools (board 8), the Payflow pool page (9) and comments (9f) ----

  static final harlowPhysio2 = PoolMember(businessName: 'Harlow Physio Ltd', joinedAt: DateTime(2026, 12, 6, 17));

  static final myPayflowPool = Pool(
    id: 'p_payflow_1',
    deal: payflowDeal,
    number: 1,
    status: PoolStatus.forming,
    startedBy: 'Aisha Okafor, Bright Dental',
    members: [brightDental, harlowPhysio2],
  );

  static final brightdesk = const Vendor(
    id: 'v_brightdesk',
    name: 'Brightdesk',
    tagline: 'Help desk for small teams',
    grade: Grade.good,
    brandColor: 0xFF9AA6BF,
  );

  static final brightdeskDeal = Deal(
    id: 'd_brightdesk',
    vendor: brightdesk,
    category: 'Customer support',
    dealType: DealType.monthly,
    normalPrice: const Money.whole(30, gbp),
    tierPrices: const {3: Money.whole(22, gbp), 4: Money.whole(20, gbp), 5: Money.whole(18, gbp)},
    term: const PoolTerm.fixed(6),
  );

  static List<PoolMember> _members(int n, {bool withYou = true}) => [
    if (withYou) PoolMember(businessName: 'Bright Dental Ltd', joinedAt: DateTime(2026, 9), isYou: true),
    for (var i = withYou ? 1 : 0; i < n; i++)
      PoolMember(businessName: 'Business ${i + 1}', joinedAt: DateTime(2026, 9)),
  ];

  static final myPools = [
    MyPool(
      seatId: 's_payflow',
      seatStatus: SeatStatus.pledged,
      pool: myPayflowPool,
      priceNow: const Money.whole(38, gbp),
      shareSlug: 'payflow-bright-dental',
    ),
    MyPool(
      seatId: 's_shieldbox',
      seatStatus: SeatStatus.active,
      pool: Pool(
        id: 'p_shieldbox_2',
        deal: shieldboxDeal,
        number: 2,
        status: PoolStatus.live,
        startedBy: 'Kettle & Co',
        members: [
          PoolMember(businessName: 'Bright Dental Ltd', joinedAt: DateTime(2026, 9), isYou: true),
          PoolMember(businessName: 'Harlow Physio Ltd', joinedAt: DateTime(2026, 9)),
          PoolMember(businessName: 'Northside Dental', joinedAt: DateTime(2026, 9)),
          PoolMember(businessName: 'Kettle & Co', joinedAt: DateTime(2026, 9), startedPool: true),
        ],
      ),
      priceNow: const Money.whole(24, gbp),
      shareSlug: 'shieldbox-kettle',
      nextBillAt: DateTime(2026, 12, 12),
    ),
    MyPool(
      seatId: 's_clearcall',
      seatStatus: SeatStatus.active,
      pool: Pool(
        id: 'p_clearcall_1',
        deal: clearcallDeal,
        number: 1,
        status: PoolStatus.live,
        startedBy: 'Bright Dental',
        members: _members(5),
      ),
      priceNow: const Money.whole(38, gbp),
      shareSlug: 'clearcall-bright-dental',
      nextBillAt: DateTime(2026, 12, 20),
    ),
    MyPool(
      seatId: 's_brightdesk',
      seatStatus: SeatStatus.ended,
      pool: Pool(
        id: 'p_brightdesk_1',
        deal: brightdeskDeal,
        number: 1,
        status: PoolStatus.ended,
        startedBy: 'Northside Vets',
        members: _members(4),
      ),
      priceNow: const Money.whole(20, gbp),
      shareSlug: 'brightdesk-northside',
      endedAt: DateTime(2026, 11),
    ),
  ];

  /// Board 9d: Kettle & Co gave notice in the Shieldbox pool.
  static final shieldboxOutlook = PoolOutlook(
    priceNow: const Money.whole(24, gbp),
    leaver: Leaver(businessName: 'Kettle & Co', leavesAt: DateTime(2027, 1, 12)),
    protectedUntil: DateTime(2027, 2, 12),
    guaranteeUntil: DateTime(2027, 4, 12),
    priceAfter: const Money.whole(28, gbp),
    waitingCount: 6,
  );

  /// Board 9e: leaving the rolling Shieldbox pool.
  static final shieldboxLeaveQuote = LeaveQuote(
    noticeDays: 30,
    leavesAt: DateTime(2027, 1, 12),
    lastMonth: const Money.whole(40, gbp),
    normalPrice: const Money.whole(40, gbp),
  );

  /// The Connect pool on the Connect pool board.
  static const tallyrollConnect = ConnectPool(
    id: 'c_tallyroll',
    shareSlug: 'x7Kp2qWm',
    vendorName: 'Tallyroll',
    startedBy: 'Harlow Physio',
    memberCount: 3,
    inviteAsks: 2,
    isMember: false,
    members: [
      ConnectMember(businessName: 'Harlow Physio Ltd', isStarter: true),
      ConnectMember(businessName: 'Kettle & Co'),
      ConnectMember(businessName: 'Northside Dental'),
    ],
    comments: [
      ConnectComment(
        id: 'cc1',
        authorBusiness: 'Harlow Physio',
        body: "I've emailed Tallyroll's sales team. They offered £32 each if 4 of us sign up.",
      ),
    ],
  );

  static final myPoolsSummary = MyPoolsSummary(
    monthlyTotal: const Money.whole(62, gbp),
    savedThisYear: const Money.whole(418, gbp),
    nextPayment: NextPayment(
      amount: const Money.whole(24, gbp),
      vendorName: 'Shieldbox',
      dueAt: DateTime(2026, 12, 12),
    ),
  );

  static const businessCard = PaymentCard(id: 'pm_4242', brand: 'visa', last4: '4242', isDefault: true);

  static const invoiceEmail = 'accounts@brightdental.co.uk';

  static final payflowComments = PoolComments(
    vendorReplyHours: 24,
    comments: [
      PoolComment(
        id: 'c1',
        body: "Asked my accountant, she's happy with the VAT invoices.",
        createdAt: DateTime(2026, 12, 4, 18),
        authorFirstName: 'Aisha',
        authorBusinessName: 'Bright Dental Ltd',
        authorStanding: Standing.trusted,
        likes: 3,
        isMine: true,
      ),
      PoolComment(
        id: 'c2',
        parentId: 'c1',
        body: 'Good to know. Do the invoices show the pool price or the normal price?',
        createdAt: DateTime(2026, 12, 5, 10),
        authorFirstName: 'Sam',
        authorBusinessName: 'Harlow Physio Ltd',
      ),
      PoolComment(
        id: 'c3',
        parentId: 'c1',
        body: 'The pool price you actually pay, with VAT shown. Your accountant can download them from Payments.',
        createdAt: DateTime(2026, 12, 5, 12),
        authorFirstName: 'Payflow',
        isVendor: true,
        likes: 2,
      ),
      PoolComment(
        id: 'c4',
        body: 'Can you import our staff from Sage before the pool starts?',
        createdAt: DateTime(2026, 12, 6, 14),
        authorFirstName: 'Sam',
        authorBusinessName: 'Harlow Physio Ltd',
        isQuestion: true,
      ),
    ],
  );
}
