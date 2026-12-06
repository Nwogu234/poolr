import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/portal_widgets.dart';
import '../../data/backend.dart';
import 'inspection_data.dart';
import 'inspection_repository.dart';

/// Border of the "To improve" card on board V6 (no token for it yet).
const _improveBorder = Color(0xFFF3D3AE);

/// Dashed outline of the "Add evidence" row on board V6.
const _evidenceDash = Color(0xFFC7D0E2);

/// Browser "normal" line heights the board's text uses.
final _kicker = PortalType.kicker.copyWith(height: 1.3);
final _th = PortalType.th.copyWith(height: 1.3);
final _cardTitle = PortalType.cardTitle.copyWith(height: 1.22);

/// Board V6. Draft inspection, right to reply.
class InspectionScreen extends ConsumerWidget {
  const InspectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage(
      value: ref.watch(draftInspectionProvider),
      onRetry: () => ref.invalidate(draftInspectionProvider),
      data: (report) => report == null ? const _NoInspection() : _Report(report: report),
    );
  }
}

/// No inspection has been sent to the vendor yet (not on the board).
class _NoInspection extends StatelessWidget {
  const _NoInspection();

  @override
  Widget build(BuildContext context) {
    return PortalPage(
      children: [
        Text('Inspections', style: _kicker),
        const SizedBox(height: 2),
        Semantics(header: true, child: Text('Your inspection report', style: PortalType.pageTitle)),
        const SizedBox(height: 20),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: _Card(
              title: 'No inspection yet',
              child: Text(
                'When an inspector sends you a draft report, it shows here for you to check and reply to. '
                'Nothing is published before you have seen it.',
                style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.6),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Report extends StatelessWidget {
  const _Report({required this.report});

  final DraftInspection report;

  @override
  Widget build(BuildContext context) {
    final body = PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5);

    return PortalPage(
      children: [
        Text('Inspections · ${report.quarter}', style: _kicker),
        const SizedBox(height: 2),
        Semantics(header: true, child: Text('Your draft inspection report', style: PortalType.pageTitle)),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Text.rich(
              TextSpan(
                style: body,
                children: [
                  const TextSpan(
                    text: 'This is a draft. Nothing is public yet. Read it, check the facts and reply by ',
                  ),
                  TextSpan(
                    text: report.vendorReplyDueLabel,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: PoolrColors.navy),
                  ),
                  const TextSpan(text: ". Then it's published on your profile."),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _FlexWrap(
          gap: 20,
          items: [
            _FlexItem(
              basis: 560,
              grow: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SummaryCard(report: report),
                  const SizedBox(height: 16),
                  _ScoresCard(scores: report.areaScores),
                  const SizedBox(height: 16),
                  _FlexWrap(
                    gap: 16,
                    stretch: true,
                    items: [
                      _FlexItem(
                        basis: 260,
                        child: _ListCard(
                          title: 'Strengths',
                          colour: PoolrColors.green,
                          border: PoolrColors.greenTintBorder,
                          lines: report.strengths,
                        ),
                      ),
                      _FlexItem(
                        basis: 260,
                        child: _ListCard(
                          title: 'To improve',
                          colour: PoolrColors.amber,
                          border: _improveBorder,
                          lines: report.improvements,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            _FlexItem(
              basis: 320,
              grow: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ReplyCard(inspectionId: report.id),
                  const SizedBox(height: 16),
                  _Card(
                    title: 'How this was made',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Transform.translate(
                          offset: const Offset(0, -2),
                          child: Text(
                            report.howMade,
                            style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.6),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text('Next inspection: ${report.nextInspection}', style: _kicker),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Card(
                    title: 'Past reports',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final p in report.pastReports)
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: '${p.quarter} · '),
                                TextSpan(
                                  text: p.grade,
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                TextSpan(text: ' · ${p.detail}'),
                              ],
                            ),
                            style: PoolrType.bodySm.copyWith(height: 1.9),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _FlexItem {
  const _FlexItem({required this.basis, this.grow = 1, required this.child});

  final double basis;
  final double grow;
  final Widget child;
}

/// A CSS `display:flex; flex-wrap:wrap` row of items with a flex basis and
/// grow: side by side when they all fit, otherwise stacked full width.
class _FlexWrap extends StatelessWidget {
  const _FlexWrap({required this.items, required this.gap, this.stretch = false});

  final List<_FlexItem> items;
  final double gap;

  /// Give side-by-side items the same height (CSS align-items: stretch).
  final bool stretch;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final basis = items.fold<double>(0, (s, i) => s + i.basis) + gap * (items.length - 1);
        if (basis > width) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++) ...[if (i > 0) SizedBox(height: gap), items[i].child],
            ],
          );
        }
        final free = width - basis;
        final grow = items.fold<double>(0, (s, i) => s + i.grow);
        final row = Row(
          crossAxisAlignment: stretch ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              SizedBox(width: items[i].basis + free * items[i].grow / grow, child: items[i].child),
            ],
          ],
        );
        return stretch ? IntrinsicHeight(child: row) : row;
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.report});

  final DraftInspection report;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: PoolrColors.goodTint, borderRadius: BorderRadius.circular(99)),
          child: Text(report.grade, style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.blue)),
        ),
        const SizedBox(height: 10),
        Text(report.summary, style: PoolrType.bodyMd.copyWith(height: 1.6)),
        const SizedBox(height: 8),
        Text(report.gradeBands, style: _kicker),
      ],
    );
    return _Card(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final ring = _ScoreRing(score: report.score);
          if (constraints.maxWidth < 120 + 20 + 260) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [ring, const SizedBox(height: 20), text],
            );
          }
          return Row(
            children: [
              ring,
              const SizedBox(width: 20),
              Expanded(child: text),
            ],
          );
        },
      ),
    );
  }
}

/// The 120px score ring: a blue arc for the score out of 100 on a Line
/// track, 14px thick, starting at the top and going clockwise.
class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Score $score of 100',
      excludeSemantics: true,
      child: SizedBox(
        width: 120,
        height: 120,
        child: CustomPaint(
          painter: _RingPainter(score / 100),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$score', style: PortalType.big.copyWith(height: 1.15)),
                Text('of 100', style: _kicker),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.fraction);

  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(c, r, Paint()..color = PoolrColors.line);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * fraction, true, Paint()..color = PoolrColors.blue);
    canvas.drawCircle(c, r - 14, Paint()..color = PoolrColors.white);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fraction != fraction;
}

class _ScoresCard extends StatelessWidget {
  const _ScoresCard({required this.scores});

  final List<AreaScore> scores;

  static const _tableWidth = 658.0;

  @override
  Widget build(BuildContext context) {
    return _Card(
      title: 'Scores by area',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.max(constraints.maxWidth, _tableWidth);
          final table = SizedBox(width: width, child: _table(context, width));
          if (constraints.maxWidth >= _tableWidth) return table;
          return SingleChildScrollView(scrollDirection: Axis.horizontal, child: table);
        },
      ),
    );
  }

  Widget _table(BuildContext context, double width) {
    const cell = EdgeInsets.symmetric(horizontal: 10, vertical: 12);
    const head = EdgeInsets.symmetric(horizontal: 10, vertical: 8);
    Widget th(String text) => Padding(
      padding: head,
      child: Text(text, style: _th),
    );
    final td = PoolrType.bodySm.copyWith(height: 1.36);

    return Table(
      columnWidths: {
        0: const FixedColumnWidth(176),
        1: const FixedColumnWidth(73),
        2: FixedColumnWidth(width * 0.4),
        3: const FlexColumnWidth(),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: PoolrColors.line)),
          ),
          children: [th('Area'), th('Score'), th(''), th('Evidence')],
        ),
        for (final s in scores)
          TableRow(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: PoolrColors.divider)),
            ),
            children: [
              Padding(
                padding: cell,
                child: Text(s.area, style: td),
              ),
              Padding(
                padding: cell,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${s.score}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: ' / ${s.max}'),
                    ],
                  ),
                  style: td,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: _Bar(fraction: s.fraction),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _TextLink(label: s.evidence, onTap: () => context.go(s.evidenceRoute)),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final colour = fraction >= 0.9
        ? PoolrColors.green
        : fraction >= 0.5
        ? PoolrColors.blue
        : PoolrColors.amber;
    return Container(
      height: 8,
      decoration: BoxDecoration(color: PoolrColors.line, borderRadius: BorderRadius.circular(9)),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: fraction,
        child: Container(
          decoration: BoxDecoration(color: colour, borderRadius: BorderRadius.circular(9)),
        ),
      ),
    );
  }
}

/// Plain blue link text, regular weight, as the board's table links.
class _TextLink extends StatelessWidget {
  const _TextLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text(label, style: PoolrType.bodySm.copyWith(color: PoolrColors.blue)),
          ),
        ),
      ),
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({required this.title, required this.colour, required this.border, required this.lines});

  final String title;
  final Color colour;
  final Color border;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final style = PoolrType.bodySm.copyWith(height: 1.7);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: _cardTitle.copyWith(color: colour)),
          ),
          const SizedBox(height: 10),
          for (final line in lines)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(5, 10, 8, 0),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(color: PoolrColors.navy, shape: BoxShape.circle),
                  ),
                ),
                Expanded(child: Text(line, style: style)),
              ],
            ),
        ],
      ),
    );
  }
}

class _ReplyCard extends ConsumerStatefulWidget {
  const _ReplyCard({required this.inspectionId});

  final String inspectionId;

  @override
  ConsumerState<_ReplyCard> createState() => _ReplyCardState();
}

class _ReplyCardState extends ConsumerState<_ReplyCard> {
  late final TextEditingController _text = TextEditingController(text: ref.read(inspectionReplyProvider).text);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Runs a write, then reloads the report; a refusal is shown under the buttons.
  Future<void> _run(Future<void> Function(InspectionRepository repo) write) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await write(InspectionRepository(ref.read(poolrApiProvider)));
      ref.invalidate(draftInspectionProvider);
      await ref.read(draftInspectionProvider.future);
    } on PoolrRpcException catch (e) {
      if (mounted) setState(() => _error = _refusal(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _send() {
    final reply = ref.read(inspectionReplyProvider);
    _run(
      (repo) => repo.reply(
        inspectionId: widget.inspectionId,
        kind: reply.kind,
        reply: reply.text,
        showPublic: reply.showPublic,
      ),
    );
  }

  void _accept() => _run((repo) => repo.accept(widget.inspectionId));

  @override
  Widget build(BuildContext context) {
    // Keep the box in step when the reply comes back from the backend.
    ref.listen(inspectionReplyProvider.select((r) => r.text), (_, text) {
      if (_text.text != text) _text.text = text;
    });
    final reply = ref.watch(inspectionReplyProvider);
    final notifier = ref.read(inspectionReplyProvider.notifier);
    final open = reply.status == ReplyStatus.draft && !_busy;
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: PoolrColors.field),
    );

    return _Card(
      title: 'Your right to reply',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Transform.translate(
            offset: const Offset(0, -2),
            child: Text(
              "Point out anything that's factually wrong and attach proof. An inspector reads every reply. "
              'Your reply can be shown under the report if you like.',
              style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.6),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'What is it about?',
            style: _kicker.copyWith(fontWeight: FontWeight.w700, color: PoolrColors.ink),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final kind in ReplyKind.values)
                _KindChip(
                  label: kind.label,
                  selected: reply.kind == kind,
                  onTap: open ? () => notifier.setKind(kind) : null,
                ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 120,
            child: TextField(
              controller: _text,
              enabled: open,
              onChanged: notifier.setText,
              expands: true,
              maxLines: null,
              textAlignVertical: TextAlignVertical.top,
              style: PoolrType.bodySm.copyWith(height: 1.3),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.all(12),
                border: fieldBorder,
                enabledBorder: fieldBorder,
                disabledBorder: fieldBorder,
                focusedBorder: fieldBorder.copyWith(borderSide: const BorderSide(color: PoolrColors.blue)),
              ),
            ),
          ),
          // 10 on the board, plus the gap a browser leaves under an inline textarea.
          const SizedBox(height: 14),
          CustomPaint(
            painter: const _DashedBorder(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  const Icon(LucideIcons.paperclip, size: 14, color: PoolrColors.slate),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text('Add evidence: screenshots, emails, logs', style: _kicker.copyWith(height: 1.4)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            checked: reply.showPublic,
            enabled: open,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: open ? () => notifier.setShowPublic(!reply.showPublic) : null,
              child: Row(
                children: [
                  const SizedBox(width: 3),
                  _Check(checked: reply.showPublic),
                  const SizedBox(width: 11),
                  Expanded(child: Text('Show my reply under the published report', style: PoolrType.bodySm)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          _ReplyButton(label: 'Send reply', primary: true, onTap: open ? _send : null),
          const SizedBox(height: 8),
          _ReplyButton(label: 'No changes, publish as it is', primary: false, onTap: open ? _accept : null),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(_error!, style: PoolrType.bodySm.copyWith(color: PoolrColors.red)),
            ),
          ],
        ],
      ),
    );
  }
}

class _KindChip extends StatelessWidget {
  const _KindChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? PoolrColors.blue : PoolrColors.white,
        shape: StadiumBorder(side: selected ? BorderSide.none : const BorderSide(color: PoolrColors.field)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: selected ? 6 : 5),
            child: Padding(
              padding: EdgeInsets.all(selected ? 0 : 1),
              child: Text(
                label,
                style: selected
                    ? PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.white, height: 1.35)
                    : PoolrType.bodySm.copyWith(fontSize: 13, height: 1.35),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The browser checkbox drawn on the board: 13px, blue when ticked.
class _Check extends StatelessWidget {
  const _Check({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 13,
      height: 13,
      decoration: BoxDecoration(
        color: checked ? PoolrColors.blue : PoolrColors.white,
        borderRadius: BorderRadius.circular(3),
        border: checked ? null : Border.all(color: PoolrColors.slate),
      ),
      child: checked ? const Icon(LucideIcons.check, size: 11, color: PoolrColors.white) : null,
    );
  }
}

class _ReplyButton extends StatelessWidget {
  const _ReplyButton({required this.label, required this.primary, required this.onTap});

  final String label;
  final bool primary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final bg = primary ? PoolrColors.blue : PoolrColors.white;
    return Semantics(
      button: true,
      enabled: enabled,
      child: SizedBox(
        height: primary ? 44 : 45,
        child: Material(
          color: enabled ? bg : bg.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: primary ? BorderSide.none : const BorderSide(color: PoolrColors.field),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            highlightColor: primary ? PoolrColors.deepBlue : PoolrColors.lightBlue,
            child: Center(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: PoolrType.strong.copyWith(
                  fontSize: 15,
                  color: primary
                      ? PoolrColors.white
                      : enabled
                      ? PoolrColors.blue
                      : PoolrColors.blue.withValues(alpha: 0.5),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)));
    final paint = Paint()
      ..color = _evidenceDash
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 3, metric.length)), paint);
        d += 6;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => false;
}

/// PortalCard with the board's tighter h2 line height (white, Line border,
/// 16 radius, 20 padding, title then 10 gap).
class _Card extends StatelessWidget {
  const _Card({this.title, required this.child});

  final String? title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PoolrColors.line),
      ),
      child: title == null
          ? child
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(header: true, child: Text(title!, style: _cardTitle)),
                const SizedBox(height: 10),
                child,
              ],
            ),
    );
  }
}

/// A backend refusal in plain words: its hint when there is one.
String _refusal(PoolrRpcException e) {
  final hint = e.hint?.trim();
  if (hint != null && hint.isNotEmpty) return hint;
  return switch (e.code) {
    'NOT_FOUND' => 'Only the account owner can reply to an inspection.',
    'WRONG_STATE' => "This report can't be changed now.",
    PoolrRpcException.network => "We couldn't reach Poolr. Check your connection and try again.",
    _ => "That didn't work. Please try again.",
  };
}
