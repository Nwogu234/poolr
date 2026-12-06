import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/admin_api.dart';
import '../../providers.dart';

/// How a rule's number is stored in `rules.value` and shown in its box.
enum RuleUnit {
  /// Basis points (`*_bps`): 1000 is shown as "10%".
  percentBps,

  /// Minor units (`*_minor`): 50000 is shown as "£500".
  money,

  /// A plain count (months, days, strikes, seats).
  count;

  static RuleUnit of(String key) => key.endsWith('_bps')
      ? RuleUnit.percentBps
      : key.endsWith('_minor')
      ? RuleUnit.money
      : RuleUnit.count;
}

/// Shows a stored rule value as the board writes it ("10%", "£2", "6").
String formatRuleValue(String key, Object? value, {MoneyFormat money = const MoneyFormat(), String currency = 'GBP'}) {
  if (value is! num) return value?.toString() ?? '';
  switch (RuleUnit.of(key)) {
    case RuleUnit.percentBps:
      return '${_trim(value / 100)}%';
    case RuleUnit.money:
      return money.format(Money(value.round(), currency));
    case RuleUnit.count:
      return _trim(value);
  }
}

String _trim(num n) => n == n.roundToDouble() ? n.round().toString() : n.toString();

/// Reads what an admin typed in a rule box back into the stored number
/// ("11%" -> 1100, "£400" -> 40000, "7" -> 7). null when it isn't a
/// number or is negative (`request_rule_change` refuses both).
num? parseRuleValue(String key, String text) {
  final t = text.trim();
  switch (RuleUnit.of(key)) {
    case RuleUnit.percentBps:
      final n = double.tryParse(t.replaceAll('%', '').trim());
      return n == null || n < 0 ? null : (n * 100).round();
    case RuleUnit.money:
      if (t.contains('-')) return null;
      final n = double.tryParse(t.replaceAll(RegExp(r'[^0-9.]'), ''));
      return n == null ? null : (n * 100).round();
    case RuleUnit.count:
      final n = num.tryParse(t);
      return n == null || n < 0 ? null : n;
  }
}

// ---------------------------------------------------------------------------
// Rows as the API returns them
// ---------------------------------------------------------------------------

/// A row of the `rules` table (country_code null = the global default).
class RuleRow {
  const RuleRow({required this.key, required this.countryCode, required this.value, this.description});

  factory RuleRow.fromJson(Map<String, Object?> j) => RuleRow(
    key: j['key']! as String,
    countryCode: j['country_code'] as String?,
    value: j['value'],
    description: j['description'] as String?,
  );

  final String key;
  final String? countryCode;
  final Object? value;
  final String? description;
}

/// A row of the `countries` table.
class CountryRow {
  const CountryRow({
    required this.code,
    required this.name,
    required this.currency,
    required this.taxLabel,
    required this.businessCheck,
    required this.status,
  });

  factory CountryRow.fromJson(Map<String, Object?> j) => CountryRow(
    code: j['code']! as String,
    name: j['name']! as String,
    currency: j['currency']! as String,
    taxLabel: j['tax_label']! as String,
    businessCheck: j['business_check']! as String,
    status: j['status']! as String,
  );

  final String code;
  final String name;
  final String currency;
  final String taxLabel;

  /// 'companies_house' | 'ein_state_registry'.
  final String businessCheck;

  /// 'live' | 'setting_up'.
  final String status;
}

/// A line of `rule_change_log`: one applied setting.
class RuleLogRow {
  const RuleLogRow({
    required this.at,
    required this.setting,
    required this.oldValue,
    required this.newValue,
    required this.requestedBy,
    required this.approvedBy,
    this.summary,
  });

  factory RuleLogRow.fromJson(Map<String, Object?> j) => RuleLogRow(
    at: DateTime.parse(j['at']! as String),
    setting: j['setting']! as String,
    oldValue: j['old_value'],
    newValue: j['new_value'],
    requestedBy: j['requested_by'] as String?,
    approvedBy: j['approved_by'] as String?,
    summary: j['summary'] as String?,
  );

  final DateTime at;

  /// Rule key, with ':CC' for a country override ('fee.standard_bps:US').
  final String setting;
  final Object? oldValue;
  final Object? newValue;
  final String? requestedBy;
  final String? approvedBy;

  /// FIXTURE-ONLY (contract gap): the board's log lines ("US sales tax
  /// turned on") aren't `{setting, old, new}` of a rule on this page.
  final String? summary;
}

/// What a pending request asks for (`rule_change_requests_pending.kind`).
enum RuleChangeKind {
  rules,
  staffRole,

  /// A kind this version of the portal doesn't know: shown, never decided.
  unknown;

  static RuleChangeKind fromApi(String? s) => switch (s) {
    'rules' => rules,
    'staff_role' => staffRole,
    _ => unknown,
  };
}

/// One setting in a pending `rules` request.
class PendingRuleSetting {
  const PendingRuleSetting({
    required this.key,
    required this.countryCode,
    required this.value,
    required this.label,
    required this.oldValue,
  });

  factory PendingRuleSetting.fromJson(Map<String, Object?> j) => PendingRuleSetting(
    key: j['key'] as String? ?? '',
    countryCode: j['country_code'] as String?,
    value: j['value'],
    label: j['label'] as String?,
    oldValue: j['old_value'],
  );

  final String key;

  /// null = all countries.
  final String? countryCode;
  final Object? value;

  /// The server's name for the setting.
  final String? label;
  final Object? oldValue;
}

/// A row of `rule_change_requests_pending()`: a rules change or a staff role
/// grant waiting for a second admin.
class PendingRuleChange {
  const PendingRuleChange({
    required this.requestId,
    required this.kind,
    required this.isMine,
    required this.requestedBy,
    this.reason,
    this.createdAt,
    this.settings = const [],
    this.role,
    this.requestedDisplayName,
    this.targetEmail,
    this.targetCurrentRole,
    this.targetCurrentlyActive,
  });

  factory PendingRuleChange.fromJson(Map<String, Object?> j) {
    final kind = RuleChangeKind.fromApi(j['kind'] as String?);
    final changes = j['changes'];
    final staff = kind == RuleChangeKind.staffRole && changes is Map
        ? changes.cast<String, Object?>()
        : const <String, Object?>{};
    final target = switch (j['target']) {
      final Map<Object?, Object?> m => m.cast<String, Object?>(),
      _ => const <String, Object?>{},
    };
    return PendingRuleChange(
      requestId: j['request_id']! as String,
      kind: kind,
      isMine: j['is_mine'] == true,
      requestedBy: j['requested_by'] as String? ?? 'Another admin',
      reason: j['reason'] as String?,
      createdAt: DateTime.tryParse(j['created_at'] as String? ?? ''),
      settings: kind == RuleChangeKind.rules && changes is List
          ? [for (final c in changes.whereType<Map<Object?, Object?>>()) PendingRuleSetting.fromJson(c.cast())]
          : const [],
      role: staff['role'] as String?,
      requestedDisplayName: staff['requested_display_name'] as String?,
      targetEmail: target['email'] as String?,
      targetCurrentRole: target['current_role'] as String?,
      targetCurrentlyActive: target['currently_active'] as bool?,
    );
  }

  final String requestId;
  final RuleChangeKind kind;

  /// The signed-in admin asked for it (server-side check): they can't
  /// decide it.
  final bool isMine;

  /// Who asked, as the server names them.
  final String requestedBy;
  final String? reason;
  final DateTime? createdAt;

  /// `rules` requests: each setting with its old and new value.
  final List<PendingRuleSetting> settings;

  /// `staff_role` requests: the role asked for.
  final String? role;

  /// `staff_role` requests: the name the requester typed. Not checked by
  /// anyone; never shown as verified.
  final String? requestedDisplayName;

  /// `staff_role` requests: the account's email, from the server. This is
  /// who the role goes to.
  final String? targetEmail;
  final String? targetCurrentRole;
  final bool? targetCurrentlyActive;
}

// ---------------------------------------------------------------------------
// What the screen shows
// ---------------------------------------------------------------------------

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

/// A line of the change log: an applied change (`rule_change_log`) or a
/// request still waiting for a second admin (`rule_change_requests_pending`).
class RuleChangeEntry {
  const RuleChangeEntry({
    required this.date,
    required this.what,
    required this.by,
    this.approvedBy,
    this.requestId,
    this.mine = false,
    this.kind = RuleChangeKind.rules,
    this.noTarget = false,
  });

  /// "3 Dec".
  final String date;

  /// "Payroll slots 2 → 3".
  final String what;
  final String by;

  /// null while waiting for a second admin (decide_rule_change).
  final String? approvedBy;

  /// The pending request's id, for `decide_rule_change`.
  final String? requestId;

  /// Requested by the signed-in admin: they can't decide it themselves.
  final bool mine;

  /// What the pending request asks for. Unknown kinds are shown but never
  /// decided here.
  final RuleChangeKind kind;

  /// A staff role request whose account the server didn't name: never
  /// approved here, since nobody can see who would get the role.
  final bool noTarget;

  bool get pending => approvedBy == null;

  /// Approve / Reject are offered: another admin's request of a kind this
  /// portal knows. The server checks again.
  bool get decidable => pending && requestId != null && !mine && kind != RuleChangeKind.unknown && !noTarget;

  String get line => switch (kind) {
    RuleChangeKind.staffRole when pending => '$date · $what, asked by $by · waiting for a second admin',
    _ => '$date · $what · $by, ${pending ? 'waiting for a second admin' : 'approved by $approvedBy'}',
  };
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
    required this.secondApproverLimit,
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

  /// C4: refunds and releases over this need a second admin.
  final RuleField secondApproverLimit;

  /// "Leaver's last month charged at" choice.
  final String leaverPrice;
  final List<RuleField> leaving;

  /// Fixed choices after the leaving numbers (label, bold value).
  final List<(String, String)> leavingFixed;
  final List<RuleField> missedPayments;
  final List<(String, String)> missedFixed;
  final RuleField missedReserve;
  final List<CountryRule> countries;

  /// Pending requests first, then applied changes; newest first.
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
    secondApproverLimit,
    ...leaving,
    ...missedPayments,
    missedReserve,
  ];
}

/// Rule keys (supabase/migrations: foundation and payouts seeds) and the
/// labels the page gives them.
abstract final class RuleKeys {
  static const feeStandard = 'fee.standard_bps';
  static const feeMinSeat = 'fee.min_per_seat_minor';
  static const feeLowerAbove = 'fee.lower_rate_threshold_minor';
  static const feeLowerRate = 'fee.lower_rate_bps';
  static const trustedMonths = 'standing.trusted_months';
  static const longStandingMonths = 'standing.long_standing_months';
  static const outstandingFrom = 'grade.outstanding_from';
  static const outstandingFee = 'grade.outstanding_fee_bps';
  static const outstandingPayoutDays = 'grade.outstanding_payout_days';
  static const goodFrom = 'grade.good_from';
  static const goodFee = 'grade.good_fee_bps';
  static const riFrom = 'grade.requires_improvement_from';
  static const riFee = 'grade.requires_improvement_fee_bps';
  static const strikeWarnings = 'strike.warnings';
  static const strikeFee = 'strike.penalty_fee_bps';
  static const strikeReserve = 'strike.reserve_bps';
  static const strikePenaltyMonths = 'strike.penalty_months';
  static const strikeSuspendAt = 'strike.suspend_at';
  static const strikeExpireMonths = 'strike.expire_clean_months';
  static const poolDefaultStart = 'pool.default_start_at';
  static const poolMaxSeats = 'pool.max_seats';
  static const firstHoldDays = 'payout.new_vendor_first_hold_days';
  static const setupHoldDays = 'payout.setup_hold_days';
  static const noticeDays = 'leave.notice_days';

  /// C4 threshold: the second-admin limit row.
  static const secondApproval = 'refund.second_approval_minor';
  static const leaverMonths = 'leave.leaver_months';
  static const guaranteeMonths = 'leave.guarantee_months';
  static const guaranteeCap = 'leave.guarantee_cap_minor';
  static const retries = 'billing.retries';
  static const retryDays = 'billing.retry_over_days';
  static const poolrReserve = 'billing.poolr_reserve_bps';

  static const labels = {
    feeStandard: 'Standard fee',
    feeMinSeat: 'Minimum per seat, per month',
    feeLowerAbove: 'Lower rate above',
    feeLowerRate: 'Lower rate',
    trustedMonths: 'Trusted after on-time months',
    longStandingMonths: 'Long-standing after months',
    outstandingFrom: 'Outstanding score from',
    outstandingFee: 'Outstanding fee',
    goodFrom: 'Good score from',
    goodFee: 'Good fee',
    riFrom: 'Requires improvement score from',
    riFee: 'Requires improvement fee',
    strikeWarnings: 'Warnings before penalties',
    strikeFee: 'From next strike: fee',
    strikeReserve: 'Protection Reserve, share of payout',
    strikePenaltyMonths: 'Penalty lasts (months)',
    strikeSuspendAt: 'Suspend at strike',
    strikeExpireMonths: 'Strike expires after clean months',
    poolDefaultStart: 'Default businesses to start',
    poolMaxSeats: 'Max businesses per pool',
    firstHoldDays: 'First payout hold, new vendor (days)',
    setupHoldDays: 'Hold after setup (days)',
    noticeDays: 'Notice to leave a pool (days)',
    secondApproval: 'Refunds and releases over this need a second admin',
    leaverMonths: 'Months covered by the leaver',
    guaranteeMonths: 'Poolr price guarantee, extra months',
    guaranteeCap: 'Guarantee cap per seat',
    retries: 'Payment retries',
    retryDays: 'Over days',
    poolrReserve: 'Poolr reserve, share of fee',
  };
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "3 Dec".
String shortDate(DateTime d) {
  final l = d.isUtc ? d.toLocal() : d;
  return '${l.day} ${_months[l.month - 1]}';
}

/// "Finance" for 'finance'.
String _roleLabel(String? role) => switch (role) {
  null || '' => 'unknown',
  final r => '${r[0].toUpperCase()}${r.substring(1).replaceAll('_', ' ')}',
};

/// " (now Inspector)", " (now Inspector, switched off)" or " (not staff yet)".
String _currentRoleNote(PendingRuleChange p) {
  final now = p.targetCurrentRole;
  if (now == null || now.isEmpty) return ' (not staff yet)';
  return ' (now ${_roleLabel(now)}${p.targetCurrentlyActive == false ? ', switched off' : ''})';
}

bool _sameCountry(String? rowCode, AdminCountry country) =>
    rowCode != null && displayCountryCode(rowCode) == displayCountryCode(country.code);

/// Builds the page from the reads. With a country picked, a country's own
/// rule row wins over the global default (country_code null).
RulesData buildRulesData({
  required List<RuleRow> rules,
  required List<CountryRow> countries,
  required List<RuleLogRow> log,
  required List<PendingRuleChange> pending,
  AdminCountry? country,
  MoneyFormat money = const MoneyFormat(),
  int fallbackSecondApprover = 50000,
}) {
  final currency = country?.currency ?? 'GBP';
  Object? raw(String key) {
    RuleRow? global;
    for (final r in rules.where((r) => r.key == key)) {
      if (country != null && _sameCountry(r.countryCode, country)) return r.value;
      if (r.countryCode == null) global = r;
    }
    return global?.value;
  }

  String show(String key, Object? value) => formatRuleValue(key, value, money: money, currency: currency);
  RuleField f(String key) => RuleField(key, RuleKeys.labels[key]!, show(key, raw(key)));
  final payoutDays = raw(RuleKeys.outstandingPayoutDays);

  String label(String setting) {
    final parts = setting.split(':');
    final name = RuleKeys.labels[parts.first] ?? parts.first;
    return parts.length > 1 ? '$name (${displayCountryCode(parts[1])})' : name;
  }

  String showFor(PendingRuleSetting c, Object? value) => formatRuleValue(
    c.key,
    value,
    money: money,
    currency: c.countryCode == null
        ? currency
        : AdminCountry.values.where((a) => _sameCountry(c.countryCode, a)).firstOrNull?.currency ?? currency,
  );

  String pendingWhat(PendingRuleChange p) => switch (p.kind) {
    RuleChangeKind.rules when p.settings.isNotEmpty => [
      for (final c in p.settings)
        '${c.label ?? RuleKeys.labels[c.key] ?? c.key}'
            '${c.countryCode == null ? '' : ' (${displayCountryCode(c.countryCode!)})'} '
            '${showFor(c, c.oldValue)} → ${showFor(c, c.value)}',
    ].join(', '),
    RuleChangeKind.rules => p.reason ?? 'Rule change',
    // The typed name is the requester's words, not a checked fact: the
    // account's email from the server is the identity.
    RuleChangeKind.staffRole =>
      'Give ${p.targetEmail ?? 'an unknown account'} the ${_roleLabel(p.role)} role'
          '${p.targetEmail == null ? '' : _currentRoleNote(p)}'
          '${p.requestedDisplayName == null || p.requestedDisplayName!.isEmpty ? '' : ' (name given: ${p.requestedDisplayName})'}',
    RuleChangeKind.unknown => 'Needs review in a newer version of the portal',
  };

  final entries = <RuleChangeEntry>[
    for (final p in [...pending]..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0))))
      RuleChangeEntry(
        date: p.createdAt == null ? '' : shortDate(p.createdAt!),
        what: pendingWhat(p),
        by: p.requestedBy,
        requestId: p.requestId,
        mine: p.isMine,
        kind: p.kind,
        noTarget: p.kind == RuleChangeKind.staffRole && (p.targetEmail == null || p.targetEmail!.isEmpty),
      ),
    for (final l in [...log]..sort((a, b) => b.at.compareTo(a.at)))
      RuleChangeEntry(
        date: shortDate(l.at),
        what:
            l.summary ??
            '${label(l.setting)} ${show(l.setting.split(':').first, l.oldValue)} → '
                '${show(l.setting.split(':').first, l.newValue)}',
        by: l.requestedBy ?? 'Someone',
        approvedBy: l.approvedBy ?? 'Someone',
      ),
  ];

  return RulesData(
    fee: [f(RuleKeys.feeStandard), f(RuleKeys.feeMinSeat)],
    lowerRateAbove: f(RuleKeys.feeLowerAbove),
    lowerRate: f(RuleKeys.feeLowerRate),
    standing: [f(RuleKeys.trustedMonths), f(RuleKeys.longStandingMonths)],
    standingDrops: 'Missed payment, lost chargeback',
    grades: [
      GradeBracket(
        grade: StampGrade.outstanding,
        scoreFrom: f(RuleKeys.outstandingFrom),
        fee: f(RuleKeys.outstandingFee),
        payouts: payoutDays is num ? 'Every ${_trim(payoutDays)} days' : 'Every 2 days',
      ),
      GradeBracket(
        grade: StampGrade.good,
        scoreFrom: f(RuleKeys.goodFrom),
        fee: f(RuleKeys.goodFee),
        payouts: 'Weekly',
      ),
      GradeBracket(
        grade: StampGrade.requiresImprovement,
        scoreFrom: f(RuleKeys.riFrom),
        fee: f(RuleKeys.riFee),
        payouts: 'Weekly',
      ),
      const GradeBracket(grade: StampGrade.inadequate, scoreFrom: null, fee: null, payouts: 'Held'),
    ],
    strikes: [
      f(RuleKeys.strikeWarnings),
      f(RuleKeys.strikeFee),
      f(RuleKeys.strikeReserve),
      f(RuleKeys.strikePenaltyMonths),
      f(RuleKeys.strikeSuspendAt),
      f(RuleKeys.strikeExpireMonths),
    ],
    pools: [
      f(RuleKeys.poolDefaultStart),
      f(RuleKeys.poolMaxSeats),
      f(RuleKeys.firstHoldDays),
      f(RuleKeys.setupHoldDays),
      f(RuleKeys.noticeDays),
    ],
    secondApproverLimit: RuleField(
      RuleKeys.secondApproval,
      RuleKeys.labels[RuleKeys.secondApproval]!,
      show(RuleKeys.secondApproval, raw(RuleKeys.secondApproval) ?? fallbackSecondApprover),
    ),
    leaverPrice: 'Normal price',
    leaving: [f(RuleKeys.leaverMonths), f(RuleKeys.guaranteeMonths), f(RuleKeys.guaranteeCap)],
    leavingFixed: const [
      ('Then price follows pool size', 'One tier at a time'),
      ('Auto-merge pools of the same product', 'On, only to a lower price'),
      ('Fixed-term pools', 'Committed for the term'),
    ],
    missedPayments: [f(RuleKeys.retries), f(RuleKeys.retryDays)],
    missedFixed: const [('Then', 'Removed, account frozen until paid'), ('Lost chargeback', 'Banned')],
    missedReserve: f(RuleKeys.poolrReserve),
    countries: [
      for (final c in countries)
        CountryRule(
          code: displayCountryCode(c.code),
          name: c.name,
          currency: c.currency,
          tax: c.taxLabel,
          businessCheck: switch (c.businessCheck) {
            'companies_house' => 'Companies House',
            'ein_state_registry' => 'EIN + state registry',
            final other => other,
          },
          live: c.status == 'live',
        ),
    ],
    changeLog: entries,
  );
}

// ---------------------------------------------------------------------------
// Repository and providers
// ---------------------------------------------------------------------------

/// A7 reads and writes, through the admin API only.
class RulesRepository {
  const RulesRepository(this.api);

  final AdminApi api;

  /// Table read of `rules` (all keys, every country). Integrator: map to a
  /// Supabase select on `rules`.
  Future<List<RuleRow>> rules() async => (await api.rpc('table:rules')).asMapList.map(RuleRow.fromJson).toList();

  /// Table read of `countries`.
  Future<List<CountryRow>> countries() async =>
      (await api.rpc('table:countries')).asMapList.map(CountryRow.fromJson).toList();

  /// Applied changes, newest first.
  Future<List<RuleLogRow>> changeLog({int limit = 50}) async =>
      (await api.rpc('rule_change_log', {'p_limit': limit})).asMapList.map(RuleLogRow.fromJson).toList();

  /// `rule_change_requests_pending()`: rules changes and staff role grants
  /// waiting for a second admin.
  Future<List<PendingRuleChange>> pendingRequests() async =>
      (await api.rpc('rule_change_requests_pending')).asMapList.map(PendingRuleChange.fromJson).toList();

  /// Sends edits to a second admin. Returns the request id.
  /// `p_changes` is `[{key, country_code, value}]` (country_code null = all
  /// countries), the shape the backend checks.
  Future<String> requestChange(Map<String, num> changes, String reason) async {
    final r = await api.rpc('request_rule_change', {
      'p_changes': [
        for (final MapEntry(:key, :value) in changes.entries) {'key': key, 'country_code': null, 'value': value},
      ],
      'p_reason': reason,
    });
    return r.asMap['request_id']! as String;
  }

  /// Another admin's request: approve (applies it) or reject. Returns the
  /// new status.
  Future<String> decide(String requestId, {required bool approve}) async {
    final r = await api.rpc('decide_rule_change', {'p_request_id': requestId, 'p_approve': approve});
    return r.asMap['status']! as String;
  }
}

final rulesRepositoryProvider = Provider<RulesRepository>((ref) => RulesRepository(ref.watch(adminApiProvider)));

/// Board A7, from `rules`, `countries`, `rule_change_log` and
/// `rule_change_requests_pending`, for the country picked in the side navigation.
final rulesProvider = FutureProvider<RulesData>((ref) async {
  ref.watch(signedInIdProvider);
  final repo = ref.watch(rulesRepositoryProvider);
  final country = ref.watch(countryFilterProvider);
  final money = ref.watch(moneyFormatProvider);
  final fallback = ref.watch(secondApproverLimitProvider);
  final (rules, countries, log, pending) = await (
    repo.rules(),
    repo.countries(),
    repo.changeLog(),
    repo.pendingRequests(),
  ).wait;
  return buildRulesData(
    rules: rules,
    countries: countries,
    log: log,
    pending: pending,
    country: country,
    money: money,
    fallbackSecondApprover: fallback,
  );
});

/// Requests sent from this page that the `rule_change_requests_pending` read
/// doesn't show yet, newest first.
final pendingRuleChangesProvider = NotifierProvider<PendingRuleChanges, List<RuleChangeEntry>>(PendingRuleChanges.new);

class PendingRuleChanges extends Notifier<List<RuleChangeEntry>> {
  @override
  List<RuleChangeEntry> build() {
    ref.watch(signedInIdProvider);
    return const [];
  }

  void add(RuleChangeEntry e) => state = [e, ...state];
}
