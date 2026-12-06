import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_ui/poolr_ui.dart';

/// One editable number on the rules page (a row of the `rules` table).
class RuleField {
  const RuleField(this.key, this.label, this.value);

  /// Rule key sent in `request_rule_change.p_changes`.
  final String key;

  /// What the change log and screen readers call it.
  final String label;

  /// Current value, as shown in the box ("10%", "£2", "6").
  final String value;
}

/// A grade band row of the "Grade brackets" table.
class GradeBracket {
  const GradeBracket({required this.grade, required this.scoreFrom, required this.fee, required this.payouts});

  final StampGrade grade;

  /// Editable score cut-off, or null when fixed (Inadequate starts at 0).
  final RuleField? scoreFrom;

  /// Editable fee, or null when fixed ("Paused").
  final RuleField? fee;
  final String payouts;
}

/// A row of the "Countries" table.
class CountryRule {
  const CountryRule({
    required this.code,
    required this.name,
    required this.currency,
    required this.tax,
    required this.businessCheck,
    required this.live,
  });

  /// Two-letter code shown in place of the flag ('UK').
  final String code;
  final String name;
  final String currency;
  final String tax;
  final String businessCheck;

  /// Live, or still setting up.
  final bool live;
}

/// A line of the change log (`rule_change_requests`).
class RuleChangeEntry {
  const RuleChangeEntry({required this.date, required this.what, required this.by, this.approvedBy});

  /// "3 Dec".
  final String date;

  /// "Payroll slots 2 → 3".
  final String what;
  final String by;

  /// null while waiting for a second admin (decide_rule_change).
  final String? approvedBy;

  bool get pending => approvedBy == null;

  String get line => '$date · $what · $by, ${pending ? 'waiting for a second admin' : 'approved by $approvedBy'}';
}

/// Everything on board A7.
class RulesData {
  const RulesData({
    required this.fee,
    required this.lowerRateAbove,
    required this.lowerRate,
    required this.standing,
    required this.standingDrops,
    required this.grades,
    required this.strikes,
    required this.pools,
    required this.leaverPrice,
    required this.leaving,
    required this.leavingFixed,
    required this.missedPayments,
    required this.missedFixed,
    required this.missedReserve,
    required this.countries,
    required this.changeLog,
  });

  /// "Standard fee", "Minimum per seat, per month".
  final List<RuleField> fee;
  final RuleField lowerRateAbove;
  final RuleField lowerRate;
  final List<RuleField> standing;
  final String standingDrops;
  final List<GradeBracket> grades;
  final List<RuleField> strikes;
  final List<RuleField> pools;

  /// "Leaver's last month charged at" choice.
  final String leaverPrice;
  final List<RuleField> leaving;

  /// Fixed choices after the leaving numbers (label, bold value).
  final List<(String, String)> leavingFixed;
  final List<RuleField> missedPayments;
  final List<(String, String)> missedFixed;
  final RuleField missedReserve;
  final List<CountryRule> countries;

  /// Newest first.
  final List<RuleChangeEntry> changeLog;

  /// Every editable number on the page, for change tracking.
  List<RuleField> get allFields => [
    ...fee,
    lowerRateAbove,
    lowerRate,
    ...standing,
    for (final g in grades) ...[if (g.scoreFrom != null) g.scoreFrom!, if (g.fee != null) g.fee!],
    ...strikes,
    ...pools,
    ...leaving,
    ...missedPayments,
    missedReserve,
  ];
}

/// Sample data from board A7 until the `rules` reads are wired.
const sampleRules = RulesData(
  fee: [
    RuleField('fee_standard', 'Standard fee', '10%'),
    RuleField('fee_min_seat', 'Minimum per seat, per month', '£2'),
  ],
  lowerRateAbove: RuleField('fee_lower_above', 'Lower rate above', '£500'),
  lowerRate: RuleField('fee_lower_rate', 'Lower rate', '6%'),
  standing: [
    RuleField('trusted_after_months', 'Trusted after on-time months', '6'),
    RuleField('long_standing_after_months', 'Long-standing after months', '12'),
  ],
  standingDrops: 'Missed payment, lost chargeback',
  grades: [
    GradeBracket(
      grade: StampGrade.outstanding,
      scoreFrom: RuleField('grade_outstanding_from', 'Outstanding score from', '85'),
      fee: RuleField('grade_outstanding_fee', 'Outstanding fee', '7%'),
      payouts: 'Every 2 days',
    ),
    GradeBracket(
      grade: StampGrade.good,
      scoreFrom: RuleField('grade_good_from', 'Good score from', '60'),
      fee: RuleField('grade_good_fee', 'Good fee', '10%'),
      payouts: 'Weekly',
    ),
    GradeBracket(
      grade: StampGrade.requiresImprovement,
      scoreFrom: RuleField('grade_ri_from', 'Requires improvement score from', '40'),
      fee: RuleField('grade_ri_fee', 'Requires improvement fee', '10%'),
      payouts: 'Weekly',
    ),
    GradeBracket(grade: StampGrade.inadequate, scoreFrom: null, fee: null, payouts: 'Held'),
  ],
  strikes: [
    RuleField('strike_warnings', 'Warnings before penalties', '2'),
    RuleField('strike_fee', 'From next strike: fee', '12%'),
    RuleField('strike_reserve', 'Protection Reserve, share of payout', '10%'),
    RuleField('strike_penalty_months', 'Penalty lasts (months)', '6'),
    RuleField('strike_suspend_at', 'Suspend at strike', '5'),
    RuleField('strike_expiry_months', 'Strike expires after clean months', '12'),
  ],
  pools: [
    RuleField('pool_default_businesses', 'Default businesses to start', '3'),
    RuleField('pool_max_businesses', 'Max businesses per pool', '5'),
    RuleField('payout_first_hold_days', 'First payout hold, new vendor (days)', '30'),
    RuleField('payout_setup_hold_days', 'Hold after setup (days)', '7'),
    RuleField('pool_leave_notice_days', 'Notice to leave a pool (days)', '30'),
  ],
  leaverPrice: 'Normal price',
  leaving: [
    RuleField('leaver_months_covered', 'Months covered by the leaver', '1'),
    RuleField('guarantee_extra_months', 'Poolr price guarantee, extra months', '2'),
    RuleField('guarantee_cap_seat', 'Guarantee cap per seat', '£150'),
  ],
  leavingFixed: [
    ('Then price follows pool size', 'One tier at a time'),
    ('Auto-merge pools of the same product', 'On, only to a lower price'),
    ('Fixed-term pools', 'Committed for the term'),
  ],
  missedPayments: [
    RuleField('payment_retries', 'Payment retries', '3'),
    RuleField('payment_retry_days', 'Over days', '7'),
  ],
  missedFixed: [('Then', 'Removed, account frozen until paid'), ('Lost chargeback', 'Banned')],
  missedReserve: RuleField('poolr_reserve_share', 'Poolr reserve, share of fee', '5%'),
  countries: [
    CountryRule(
      code: 'UK',
      name: 'United Kingdom',
      currency: 'GBP',
      tax: 'VAT 20%',
      businessCheck: 'Companies House',
      live: true,
    ),
    CountryRule(
      code: 'US',
      name: 'United States',
      currency: 'USD',
      tax: 'Sales tax, Stripe Tax',
      businessCheck: 'EIN + state registry',
      live: false,
    ),
  ],
  changeLog: [
    RuleChangeEntry(date: '3 Dec', what: 'Payroll slots 2 → 3', by: 'Clemence', approvedBy: 'Sam'),
    RuleChangeEntry(date: '28 Nov', what: 'US sales tax turned on', by: 'Sam', approvedBy: 'Clemence'),
  ],
);

/// The rules. Replaced by the `rules` and `rule_change_requests` reads when
/// wiring lands.
final rulesProvider = Provider<RulesData>((ref) => sampleRules);

/// Key of the second-approver limit row (C4) in `p_changes`.
const secondApproverLimitKey = 'second_approver_limit';

/// A change sent with `request_rule_change` (p_changes = {key: value}).
/// Another admin approves it with `decide_rule_change`; the server refuses
/// the requester (SECOND_ADMIN_REQUIRED).
class RuleChangeRequest {
  const RuleChangeRequest({required this.changes, required this.summary});

  final Map<String, String> changes;

  /// "Standard fee 10% → 11%", for the change log.
  final String summary;
}

/// Change log lines added on this page (pending requests), newest first.
final pendingRuleChangesProvider = NotifierProvider<PendingRuleChanges, List<RuleChangeEntry>>(PendingRuleChanges.new);

class PendingRuleChanges extends Notifier<List<RuleChangeEntry>> {
  @override
  List<RuleChangeEntry> build() => const [];

  void add(RuleChangeEntry e) => state = [e, ...state];
}
