import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../auth/reauth.dart';
import '../../data/admin_api.dart';
import '../../data/admin_errors.dart';
import '../../providers.dart';
import '../../widgets/admin_ui.dart';
import 'rules_data.dart';

/// Row text of the rules cards: 14px with the boards' 2.4 line height.
final _rowText = AdminText.body.copyWith(height: 2.4);

/// Grey note text (`.k`) with the browser's normal line height.
final _k = AdminText.k.copyWith(height: 1.3);
final _rowBold = _rowText.copyWith(fontWeight: FontWeight.w700);

const _header = AdminPageHeader(
  kicker: 'Rules and countries',
  title: 'The numbers that run Poolr',
  subtitle: "Every grade cut-off, fee, strike and hold is set here, per country if needed. Changes need a second admin's approval and are logged.",
);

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

  /// Last live value seen per key: a box is only reset when this changes
  /// (another admin's approval, a different country).
  final _live = <String, String>{};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual<AsyncValue<RulesData>>(rulesProvider, (_, next) {
      final d = next.value;
      if (d != null) _sync(d);
    }, fireImmediately: true);
  }

  void _sync(RulesData d) {
    for (final f in d.allFields) {
      _labels[f.key] = f.label;
      if (_live[f.key] == f.value) continue;
      _live[f.key] = f.value;
      _baseline[f.key] = f.value;
      final c = _controllers[f.key];
      if (c == null) {
        _controllers[f.key] = TextEditingController(text: f.value);
      } else {
        c.text = f.value;
      }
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

  /// Shows a failed write in place. Backing out of "Confirm it's you"
  /// leaves the page as it was.
  void _showError(Object e) {
    if (!mounted || (e is AdminApiException && e.code == 'REAUTH_REQUIRED')) return;
    _snack(adminErrorMessage(e));
  }

  Future<void> _requestApproval() async {
    if (_busy) return;
    final edits = _edits;
    if (edits.isEmpty) {
      _snack('Change a number first.');
      return;
    }
    final changes = <String, num>{};
    for (final e in edits.entries) {
      final v = parseRuleValue(e.key, e.value);
      if (v == null) {
        _snack('Check the values and try again.');
        return;
      }
      changes[e.key] = v;
    }
    // The board has no reason box: the summary of the edits is the reason.
    final summary = [for (final e in edits.entries) '${_labels[e.key]} ${_baseline[e.key]} → ${e.value}'].join(', ');
    final staff = ref.read(staffUserProvider);
    final repo = ref.read(rulesRepositoryProvider);
    setState(() => _busy = true);
    try {
      final reason = summary.length > 1000 ? '${summary.substring(0, 999)}…' : summary;
      final id = await withReauth(context, ref, () => repo.requestChange(changes, reason));
      if (!mounted) return;
      final now = ref.read(clockProvider)();
      ref
          .read(pendingRuleChangesProvider.notifier)
          .add(RuleChangeEntry(date: shortDate(now), what: summary, by: staff.name, requestId: id, mine: true));
      setState(() => _baseline.addAll(edits));
      ref.invalidate(rulesProvider);
      _snack('Sent to another admin for approval');
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decide(RuleChangeEntry e, {required bool approve}) async {
    if (_busy || !e.decidable) return;
    final repo = ref.read(rulesRepositoryProvider);
    setState(() => _busy = true);
    try {
      await withReauth(context, ref, () => repo.decide(e.requestId!, approve: approve));
      if (!mounted) return;
      ref.invalidate(rulesProvider);
      _snack(approve ? 'Approved. The change is live.' : 'Rejected. Nothing changed.');
    } catch (err) {
      _showError(err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  TextEditingController _controller(RuleField f) =>
      _controllers.putIfAbsent(f.key, () => TextEditingController(text: f.value));

  Widget _input(RuleField f) => _RuleInput(controller: _controller(f), label: f.label);

  Widget _inputRow(RuleField f) => _RuleRow(label: f.label, trailing: _input(f));

  Widget _logLine(RuleChangeEntry e) {
    final text = Text(e.line, style: AdminText.body.copyWith(height: 1.9));
    if (!e.pending || e.requestId == null || e.kind == RuleChangeKind.unknown) return text;
    if (!e.decidable) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          text,
          Text(
            e.noTarget && !e.mine
                ? "Can't be approved: the account it's for wasn't found. Ask for it again."
                : 'Someone else must approve this.',
            style: _k,
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: text),
        AdminLink('Approve', semanticLabel: 'Approve: ${e.what}', onPressed: () => _decide(e, approve: true)),
        const SizedBox(width: 12),
        AdminLink('Reject', semanticLabel: 'Reject: ${e.what}', onPressed: () => _decide(e, approve: false)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ref
        .watch(rulesProvider)
        .when(
          loading: () => AdminPage(
            children: [
              _header,
              const SizedBox(height: 20),
              Text('Loading the rules…', style: _k),
            ],
          ),
          error: (e, _) => AdminPage(
            children: [
              _header,
              const SizedBox(height: 20),
              Text("Couldn't load the rules. ${adminErrorMessage(e)}", style: AdminText.body),
              Align(
                alignment: Alignment.centerLeft,
                child: AdminLink('Try again', onPressed: () => ref.invalidate(rulesProvider)),
              ),
            ],
          ),
          data: _page,
        );
  }

  Widget _page(RulesData r) {
    final fetched = {for (final e in r.changeLog) ?e.requestId};
    final log = [
      for (final e in ref.watch(pendingRuleChangesProvider))
        if (!fetched.contains(e.requestId)) e,
      ...r.changeLog,
    ];

    return AdminPage(
      children: [
        _header,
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
                      _RuleInput(controller: _controller(r.lowerRateAbove), label: 'Lower rate above'),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text('at', style: _rowText),
                      ),
                      _RuleInput(controller: _controller(r.lowerRate), label: 'Lower rate'),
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
                _inputRow(r.secondApproverLimit),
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
            _RulesCard(title: 'Change log', gap: 8, rows: [for (final e in log) _logLine(e)]),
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
