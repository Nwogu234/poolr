import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/admin_api.dart';
import '../../data/admin_errors.dart';
import '../../routes.dart';
import '../../widgets/admin_ui.dart';
import 'inspection_data.dart';

/// A3. Inspection sign-off: check Claude's draft scores and report, then
/// sign off and send it to the vendor.
class InspectionScreen extends ConsumerWidget {
  const InspectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = GoRouterState.of(context).uri.queryParameters['id'];
    final draft = ref.watch(inspectionProvider(id));
    return switch (draft) {
      AsyncData(value: final d?) => _InspectionForm(key: ValueKey(d.id), draft: d, inspectionId: id),
      AsyncData() => const AdminPage(
        children: [
          AdminPageHeader(
            kicker: 'Inspections',
            title: "Check and sign off Claude's draft",
            subtitle: 'No inspections are waiting for sign-off.',
          ),
        ],
      ),
      AsyncError() => AdminPage(children: [_LoadError(onRetry: () => ref.invalidate(inspectionProvider(id)))]),
      _ => AdminPage(
        children: [Semantics(liveRegion: true, child: Text('Loading the inspection…', style: AdminText.k))],
      ),
    };
  }
}

/// "Couldn't load the inspection. Try again".
class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text("Couldn't load the inspection. ", style: AdminText.body),
        AdminLink('Try again', onPressed: onRetry),
      ],
    );
  }
}

class _InspectionForm extends ConsumerStatefulWidget {
  const _InspectionForm({super.key, required this.draft, required this.inspectionId});

  final InspectionDraft draft;

  /// The id the page was opened with (null = next waiting), to refresh it.
  final String? inspectionId;

  @override
  ConsumerState<_InspectionForm> createState() => _InspectionFormState();
}

class _InspectionFormState extends ConsumerState<_InspectionForm> {
  InspectionDraft get _draft => widget.draft;
  late final List<TextEditingController> _scores = [
    for (final a in _draft.areas) TextEditingController(text: '${a.inspector}'),
  ];

  /// Always start unticked: the inspector confirms each one every time.
  final List<bool> _checks = [for (final _ in inspectionChecks) false];
  bool _showTickError = false;
  bool _sending = false;

  @override
  void dispose() {
    for (final c in _scores) {
      c.dispose();
    }
    super.dispose();
  }

  int _scoreAt(int i) => int.tryParse(_scores[i].text) ?? 0;

  int get _total => [for (var i = 0; i < _scores.length; i++) _scoreAt(i)].fold(0, (a, b) => a + b);

  void _onScoreChanged(int i, String text) {
    // Digits only, clamped to 0..weight.
    final weight = _draft.areas[i].weight;
    var clean = text.replaceAll(RegExp(r'[^0-9]'), '');
    final value = int.tryParse(clean);
    if (value != null && value > weight) clean = '$weight';
    if (clean != text) {
      _scores[i].value = TextEditingValue(
        text: clean,
        selection: TextSelection.collapsed(offset: clean.length),
      );
    }
    setState(() {});
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _signOff() async {
    if (_sending) return;
    if (_checks.contains(false)) {
      setState(() => _showTickError = true);
      return;
    }
    final d = _draft;
    final repo = ref.read(inspectionRepositoryProvider);
    final scores = {for (var i = 0; i < d.areas.length; i++) d.areas[i].key: _scoreAt(i)};
    final changed = [for (var i = 0; i < d.areas.length; i++) _scoreAt(i) != d.areas[i].inspector].contains(true);
    setState(() => _sending = true);
    try {
      if (changed) await repo.save(d, scores);
      final result = await repo.signOff(
        d.id,
        openedEvidence: _checks[0],
        bothSidesShown: _checks[1],
        noLink: _checks[2],
      );
      if (!mounted) return;
      _snack(
        'Signed off and sent to ${d.vendorName}. '
        'They have until ${shortDate(result.vendorReplyDue)} to reply.',
      );
      ref.invalidate(inspectionProvider(widget.inspectionId));
      context.go(Routes.queue);
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      _snack(adminErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _draft;
    final total = _total;
    return AdminPage(
      children: [
        AdminPageHeader(
          kicker: 'Inspections · ${d.vendorName} · ${d.quarter}',
          title: "Check and sign off Claude's draft",
          subtitle:
              'Every sentence links to the data behind it. Change any score or wording. When you sign off, '
              "the vendor gets 10 working days to reply before it's published.",
        ),
        const SizedBox(height: 20),
        _BoardColumns(
          left: [
            AdminCard(
              title: 'Scores',
              child: AdminTable(
                columns: const ['Area', 'Weight', 'Claude', 'Your score', 'Evidence'],
                rows: [
                  for (var i = 0; i < d.areas.length; i++)
                    [
                      Text(d.areas[i].area),
                      Text('${d.areas[i].weight}'),
                      Text('${d.areas[i].claude}'),
                      _ScoreInput(
                        controller: _scores[i],
                        label: 'Your score for ${d.areas[i].area}, out of ${d.areas[i].weight}',
                        onChanged: (t) => _onScoreChanged(i, t),
                      ),
                      _EvidenceLink(d.areas[i].evidence, onPressed: () => _snack(evidenceLinkNote)),
                    ],
                  [
                    const Text('Total', style: TextStyle(fontWeight: FontWeight.w700)),
                    Text('${d.weightTotal}'),
                    Text('${d.claudeTotal}'),
                    Text('$total', style: const TextStyle(fontWeight: FontWeight.w700)),
                    AdminGradePill(gradeForScore(total)),
                  ],
                ],
              ),
            ),
            AdminCard(
              title: 'Report text',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ReportText(spans: d.report, onEvidence: (e) => _snack('Evidence: $e. $evidenceLinkNote')),
                  const SizedBox(height: 6),
                  Text('Highlighted text is linked to evidence. Click to see it.', style: AdminText.k),
                ],
              ),
            ),
          ],
          right: [
            AdminCard(
              title: 'Before you sign',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < inspectionChecks.length; i++)
                    _CheckRow(
                      label: inspectionChecks[i],
                      checked: _checks[i],
                      onChanged: (v) => setState(() {
                        _checks[i] = v;
                        if (!_checks.contains(false)) _showTickError = false;
                      }),
                    ),
                  const SizedBox(height: 12),
                  AdminPrimaryButton(label: 'Sign off and send to vendor', onPressed: _signOff),
                  if (_showTickError) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        'Tick all three before you sign off.',
                        style: AdminText.k.copyWith(color: PoolrColors.red, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    d.replyDue == null
                        ? 'Reply window: 10 working days. Publishes after that.'
                        : 'Reply window ends ${shortDate(d.replyDue!)}. Publishes after that.',
                    style: AdminText.k,
                  ),
                ],
              ),
            ),
            // Built without AdminCard's title: this card has 8 under its title.
            AdminCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text('Trend', style: AdminText.h2)),
                  const SizedBox(height: 8),
                  Text(d.trend.join('\n'), style: AdminText.body.copyWith(height: 1.9)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// [SmallInput] with the board's 12 above and below, so the row is as tall
/// as on the board.
class _ScoreInput extends StatelessWidget {
  const _ScoreInput({required this.controller, required this.label, required this.onChanged});

  final TextEditingController controller;
  final String label;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    // The box is drawn 34 high; its tap area for screen readers is 44.
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9.5),
      child: MergeSemantics(
        child: SizedBox(
          width: 62,
          height: PoolrSpace.tap,
          child: Center(
            child: SmallInput(controller: controller, label: label, width: 62, onChanged: onChanged),
          ),
        ),
      ),
    );
  }
}

/// Evidence link in the scores table: regular-weight blue text, 44 high.
class _EvidenceLink extends StatelessWidget {
  const _EvidenceLink(this.label, {required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PoolrSpace.tap),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text(label, style: AdminText.body.copyWith(color: PoolrColors.blue)),
          ),
        ),
      ),
    );
  }
}

/// The report as plain text, with tappable tinted runs for the evidence.
class _ReportText extends StatefulWidget {
  const _ReportText({required this.spans, required this.onEvidence});

  final List<ReportSpan> spans;
  final ValueChanged<String> onEvidence;

  @override
  State<_ReportText> createState() => _ReportTextState();
}

class _ReportTextState extends State<_ReportText> {
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  TapGestureRecognizer _recognizer(VoidCallback onTap) {
    final r = TapGestureRecognizer()..onTap = onTap;
    _recognizers.add(r);
    return r;
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    final style = AdminText.body.copyWith(height: 1.7);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: PoolrColors.field),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text.rich(
        TextSpan(
          style: style,
          children: [
            for (final s in widget.spans)
              if (s.evidence == null)
                TextSpan(text: s.text)
              else
                TextSpan(
                  // Thin spaces stand in for the board's 3px padding.
                  text: ' ${s.text} ',
                  style: TextStyle(
                    background: Paint()..color = s.warning ? PoolrColors.amberTint : PoolrColors.goodTint,
                  ),
                  recognizer: _recognizer(() => widget.onEvidence(s.evidence!)),
                  mouseCursor: SystemMouseCursors.click,
                ),
          ],
        ),
      ),
    );
  }
}

/// A board checkbox row ("I opened the evidence for each score"): 13px box,
/// 28 high as drawn, with a 44-high tap area for screen readers.
class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.label, required this.checked, required this.onChanged});

  final String label;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final row = Semantics(
      checked: checked,
      label: label,
      excludeSemantics: true,
      onTap: () => onChanged(!checked),
      child: SizedBox(
        height: PoolrSpace.tap,
        child: Row(
          children: [
            const SizedBox(width: 4),
            _Box(checked: checked),
            const SizedBox(width: 11),
            Expanded(child: Text(label, style: AdminText.body)),
          ],
        ),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () => onChanged(!checked),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: SizedBox(
          height: 28,
          child: OverflowBox(minHeight: PoolrSpace.tap, maxHeight: PoolrSpace.tap, child: row),
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 13,
      height: 13,
      decoration: BoxDecoration(
        color: checked ? PoolrColors.blue : PoolrColors.white,
        border: checked ? null : Border.all(color: const Color(0xFF767676)),
        borderRadius: BorderRadius.circular(2.5),
      ),
      child: checked ? const CustomPaint(painter: _TickPainter()) : null,
    );
  }
}

class _TickPainter extends CustomPainter {
  const _TickPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final path = Path()
      ..moveTo(w * 0.22, w * 0.52)
      ..lineTo(w * 0.42, w * 0.72)
      ..lineTo(w * 0.78, w * 0.3);
    canvas.drawPath(
      path,
      Paint()
        ..color = PoolrColors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TickPainter oldDelegate) => false;
}

/// The board's two columns as CSS draws them (`flex: 3 1 520px` and
/// `flex: 2 1 320px`): each starts at its base width and shares the spare
/// width 3:2. The shared [TwoColumns] splits the whole width 3:2, which
/// makes this board's left column 16 narrower.
class _BoardColumns extends StatelessWidget {
  const _BoardColumns({required this.left, required this.right});

  final List<Widget> left;
  final List<Widget> right;

  static const _gap = 20.0;

  @override
  Widget build(BuildContext context) {
    Widget column(List<Widget> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(height: 16), items[i]],
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 520 + 320 + _gap) return column([...left, ...right]);
        final spare = c.maxWidth - _gap - 520 - 320;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 520 + spare * 3 / 5, child: column(left)),
            const SizedBox(width: _gap),
            Expanded(child: column(right)),
          ],
        );
      },
    );
  }
}
