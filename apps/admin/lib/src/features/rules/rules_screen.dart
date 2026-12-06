import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../providers.dart';
import '../../widgets/admin_ui.dart';
import '../../widgets/confirm_its_you.dart';
import 'rules_data.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Row text of the rules cards: 14px with the boards' 2.4 line height.
final _rowText = AdminText.body.copyWith(height: 2.4);

/// Grey note text (`.k`) with the browser's normal line height.
final _k = AdminText.k.copyWith(height: 1.3);
final _rowBold = _rowText.copyWith(fontWeight: FontWeight.w700);

/// A7. Rules and countries: every number that runs Poolr. Edits go to a
/// second admin for approval (request_rule_change / decide_rule_change).
class RulesScreen extends ConsumerStatefulWidget {
  const RulesScreen({super.key});

  @override
  ConsumerState<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends ConsumerState<RulesScreen> {
  final _controllers = <String, TextEditingController>{};

  /// Value each box is compared with to find edits (the live or already
  /// requested value).
  final _baseline = <String, String>{};
  final _labels = <String, String>{};

  @override
  void initState() {
    super.initState();
    final rules = ref.read(rulesProvider);
    final limit = ref.read(moneyFormatProvider).format(Money(ref.read(secondApproverLimitProvider), 'GBP'));
    for (final f in [
      ...rules.allFields,
      RuleField(secondApproverLimitKey, 'Refunds and releases over this need a second admin', limit),
    ]) {
      _controllers[f.key] = TextEditingController(text: f.value);
      _baseline[f.key] = f.value;
      _labels[f.key] = f.label;
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Fields whose box no longer matches its baseline, in page order.
  Map<String, String> get _edits => {
    for (final e in _controllers.entries)
      if (e.value.text.trim() != _baseline[e.key]) e.key: e.value.text.trim(),
  };

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _requestApproval() async {
    final edits = _edits;
    if (edits.isEmpty) {
      _snack('Change a number first.');
      return;
    }
    final staff = ref.read(staffUserProvider);
    final ok = await confirmItsYou(context, email: staff.email);
    if (!ok || !mounted) return;
    final request = RuleChangeRequest(
      changes: edits,
      summary: [for (final e in edits.entries) '${_labels[e.key]} ${_baseline[e.key]} → ${e.value}'].join(', '),
    );
    final now = ref.read(clockProvider)();
    ref
        .read(pendingRuleChangesProvider.notifier)
        .add(RuleChangeEntry(date: '${now.day} ${_months[now.month - 1]}', what: request.summary, by: staff.name));
    setState(() => _baseline.addAll(request.changes));
    _snack('Sent to another admin for approval');
  }

  Widget _input(RuleField f) => _RuleInput(controller: _controllers[f.key]!, label: f.label);

  Widget _inputRow(RuleField f) => _RuleRow(label: f.label, trailing: _input(f));

  @override
  Widget build(BuildContext context) {
    final r = ref.watch(rulesProvider);
    final log = [...ref.watch(pendingRuleChangesProvider), ...r.changeLog];

    return AdminPage(
      children: [
        const AdminPageHeader(
          kicker: 'Rules and countries',
          title: 'The numbers that run Poolr',
          subtitle: "Every grade cut-off, fee, strike and hold is set here, per country if needed. Changes need a second admin's approval and are logged.",
        ),
        const SizedBox(height: 20),
        AutoGrid(
          minWidth: 340,
          children: [
            _RulesCard(
              title: 'Poolr fee',
              note: 'Built into the one all-in price. Members never see a fee line.',
              rows: [
                for (final f in r.fee) _inputRow(f),
                _RuleRow(
                  label: 'Lower rate above',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _RuleInput(controller: _controllers[r.lowerRateAbove.key]!, label: 'Lower rate above'),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text('at', style: _rowText),
                      ),
                      _RuleInput(controller: _controllers[r.lowerRate.key]!, label: 'Lower rate'),
                    ],
                  ),
                ),
              ],
              footer: [
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: PoolrColors.goodTint, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    "Locked: deal ranking never uses price or Poolr's fee.",
                    style: PoolrType.strong.copyWith(fontSize: 13, height: 1.3, color: PoolrColors.blue),
                  ),
                ),
                const SizedBox(height: 8),
                Text('Grade bands below can lower the fee as a reward.', style: _k),
              ],
            ),
            _RulesCard(
              title: 'Member standing',
              rows: [for (final f in r.standing) _inputRow(f), _TextPairRow('Drops for', r.standingDrops)],
            ),
            _RulesCard(
              title: 'Grade brackets',
              gap: 8,
              rows: [
                _RulesTable(
                  columns: const ['Grade', 'Score from', 'Fee', 'Payouts'],
                  rows: [
                    for (final g in r.grades)
                      [
                        AdminGradePill(g.grade),
                        g.scoreFrom == null ? const Text('0') : _input(g.scoreFrom!),
                        g.fee == null ? const Text('Paused') : _input(g.fee!),
                        Text(g.payouts),
                      ],
                  ],
                ),
              ],
              footer: [
                const SizedBox(height: 8),
                Text(
                  'New vendors show "Vetted, first inspection due [month]" until their first inspection.',
                  style: _k,
                ),
              ],
            ),
            _RulesCard(
              title: 'Strikes',
              rows: [for (final f in r.strikes) _inputRow(f)],
              footer: [
                Text("Strikes count by upheld-dispute rate, so big vendors aren't punished for volume.", style: _k),
              ],
            ),
            _RulesCard(
              title: 'Pools and payouts',
              rows: [
                for (final f in r.pools) _inputRow(f),
                // C4 (approved extra, not on the board).
                _RuleRow(
                  label: _labels[secondApproverLimitKey]!,
                  trailing: _RuleInput(
                    controller: _controllers[secondApproverLimitKey]!,
                    label: _labels[secondApproverLimitKey]!,
                  ),
                ),
              ],
            ),
            _RulesCard(
              title: 'Leaving and seats',
              note: 'Whoever breaks the pool pays for the pool.',
              rows: [
                _TextPairRow("Leaver's last month charged at", r.leaverPrice),
                for (final f in r.leaving) _inputRow(f),
                for (final (l, v) in r.leavingFixed) _TextPairRow(l, v),
              ],
              footer: [
                Text(
                  "The guarantee is paid from Poolr's fee. Upheld problem with the vendor: member leaves free, vendor carries the cost. Vendor removes a member without cause: vendor carries the cost.",
                  style: _k,
                ),
              ],
            ),
            _RulesCard(
              title: 'Missed payments',
              rows: [
                for (final f in r.missedPayments) _inputRow(f),
                for (final (l, v) in r.missedFixed) _TextPairRow(l, v),
                _inputRow(r.missedReserve),
              ],
              footer: [
                Text("The reserve covers what retries can't, so members and vendors aren't out of pocket.", style: _k),
              ],
            ),
            _RulesCard(
              title: 'Countries',
              gap: 8,
              rows: [
                _RulesTable(
                  columns: const ['Country', 'Currency', 'Tax', 'Business check', 'Status'],
                  rows: [
                    for (final c in r.countries)
                      [
                        Text('${c.code} ${c.name}'),
                        Text(c.currency),
                        Text(c.tax),
                        Text(c.businessCheck),
                        c.live
                            ? const AdminPill('Live', tone: PillTone.green)
                            : const AdminPill('Setting up', tone: PillTone.amber),
                      ],
                  ],
                ),
              ],
              footer: [AdminLink('+ Add a country', onPressed: () => _snack('Adding a country is not built yet.'))],
            ),
            _RulesCard(
              title: 'Change log',
              gap: 8,
              rows: [for (final e in log) Text(e.line, style: AdminText.body.copyWith(height: 1.9))],
            ),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: _RequestButton(onPressed: _requestApproval),
        ),
      ],
    );
  }
}

/// A rules card: title, optional grey note, rows, then anything below.
class _RulesCard extends StatelessWidget {
  const _RulesCard({required this.title, required this.rows, this.note, this.footer = const [], this.gap = 10});

  final String title;
  final String? note;
  final List<Widget> rows;
  final List<Widget> footer;

  /// Space between the title (or note) and the rows.
  final double gap;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: AdminText.h2)),
          if (note != null) ...[const SizedBox(height: 4), Text(note!, style: _k)],
          SizedBox(height: gap),
          ...rows,
          ...footer,
        ],
      ),
    );
  }
}

/// Label on the left, an input (or two) on the right.
class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.label, required this.trailing});

  final String label;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: _rowText)),
        trailing,
      ],
    );
  }
}

/// Label on the left, a fixed bold choice on the right ("Normal price").
/// When both don't fit, each shrinks in proportion to its length and wraps,
/// as the board's flex row does.
class _TextPairRow extends StatelessWidget {
  const _TextPairRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final scaler = MediaQuery.textScalerOf(context);
        double width(String s, TextStyle st) => (TextPainter(
          text: TextSpan(text: s, style: st),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
        )..layout()).width;
        final base = DefaultTextStyle.of(context).style;
        final a = width(label, base.merge(_rowText));
        final b = width(value, base.merge(_rowBold));
        var wa = a;
        var wb = b;
        if (a + b > c.maxWidth) {
          wa = (a * c.maxWidth / (a + b)).floorToDouble();
          wb = c.maxWidth - wa;
        } else {
          wa = a.ceilToDouble() + 1;
          wb = b.ceilToDouble() + 1;
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            SizedBox(
              width: wa,
              child: Text(label, style: _rowText),
            ),
            SizedBox(
              width: wb,
              child: Text(value, style: _rowBold, textAlign: TextAlign.left),
            ),
          ],
        );
      },
    );
  }
}

/// The board's rule box: 64 wide plus padding and border (70 x 38).
class _RuleInput extends StatelessWidget {
  const _RuleInput({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    // Drawn 38 high as on the board; the box's semantics node is padded
    // to 44 so screen readers and switch access get a full-size target.
    return SizedBox(
      width: 70,
      height: 38,
      child: OverflowBox(
        minHeight: 44,
        maxHeight: 44,
        child: MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: SmallInput(controller: controller, label: label, width: 70),
          ),
        ),
      ),
    );
  }
}

/// A table as the rules board draws it: like [AdminTable] but with the
/// board's 12px cell padding, so rows with inputs are 63 high.
class _RulesTable extends StatelessWidget {
  const _RulesTable({required this.columns, required this.rows});

  final List<String> columns;
  final List<List<Widget>> rows;

  @override
  Widget build(BuildContext context) {
    final table = Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: PoolrColors.line)),
          ),
          children: [
            for (final c in columns)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Text(
                  c,
                  style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.slate),
                  softWrap: false,
                ),
              ),
          ],
        ),
        for (final r in rows)
          TableRow(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: PoolrColors.divider)),
            ),
            children: [
              for (final c in r)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor: 1,
                    heightFactor: 1,
                    child: DefaultTextStyle.merge(style: AdminText.body, softWrap: false, child: c),
                  ),
                ),
            ],
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: c.maxWidth),
          child: table,
        ),
      ),
    );
  }
}

/// "Request approval for changes": blue, 12/20 padding, 10 radius, bold 15.
class _RequestButton extends StatelessWidget {
  const _RequestButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PoolrColors.blue,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        hoverColor: PoolrColors.deepBlue,
        child: Semantics(
          button: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: PoolrSpace.tap),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Text(
                'Request approval for changes',
                style: PoolrType.strong.copyWith(fontSize: 15, color: PoolrColors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
