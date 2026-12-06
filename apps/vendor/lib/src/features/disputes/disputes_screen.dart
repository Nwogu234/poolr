import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/portal_widgets.dart';
import 'disputes_data.dart';

/// Board V7. Disputes: the open case with its timeline, the vendor's
/// response, their record, how strikes work and closed cases.
class DisputesScreen extends ConsumerWidget {
  const DisputesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(disputesPageProvider);
    final count = data.open.length;
    final left = [
      for (final d in data.open) ...[
        _CaseCard(dispute: d),
        const SizedBox(height: 16),
        _ResponseCard(dispute: d, draft: data.draftReply, initial: data.suggestedAction),
      ],
    ];
    final right = [
      _RecordCard(record: data.record),
      const SizedBox(height: 16),
      const _StrikesCard(),
      const SizedBox(height: 16),
      _ClosedCard(closed: data.closed),
    ];

    return PortalPage(
      children: [
        Text('Disputes', style: PortalType.kicker),
        const SizedBox(height: 2),
        Semantics(
          header: true,
          child: Text('$count open dispute${count == 1 ? '' : 's'}', style: PortalType.pageTitle),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Text(
              "Most disputes end when the vendor fixes things directly. If you can't agree, a Poolr reviewer "
              'decides using what both sides send.',
              style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, c) {
            // Board: flex 3 1 520px and flex 2 1 300px with a 20 gap, wrapping when narrow.
            if (c.maxWidth < 840) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [...left, const SizedBox(height: 20), ...right],
              );
            }
            final extra = c.maxWidth - 840;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 520 + extra * 3 / 5,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: left),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: right),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

final _k = PortalType.kicker;

/// h2 with the browser's line box for Bricolage at 18 (about 22 high).
final _h2 = PortalType.cardTitle.copyWith(height: 1.22);

/// PortalCard with an h2 title and the board's gap under it (10, 12 or 8).
class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child, this.gap = 10});

  final String title;
  final Widget child;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: _h2)),
          SizedBox(height: gap),
          child,
        ],
      ),
    );
  }
}

final _body = PoolrType.bodySm;

class _CaseCard extends StatelessWidget {
  const _CaseCard({required this.dispute});

  final VendorDispute dispute;

  @override
  Widget build(BuildContext context) {
    final due = dispute.vendorReplyDueLabel;
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${dispute.poolName} · ${dispute.businessName}', style: _k),
                  const SizedBox(height: 4),
                  Semantics(header: true, child: Text(dispute.details, style: _h2)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(color: PoolrColors.amberTint, borderRadius: BorderRadius.circular(99)),
                child: Text(
                  'Reply by $due',
                  style: PoolrType.small.copyWith(fontWeight: FontWeight.w700, color: PoolrColors.amber),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.only(left: 16),
            decoration: const BoxDecoration(
              border: Border(left: BorderSide(color: PoolrColors.line, width: 2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, e) in dispute.events.indexed) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _EventEntry(event: e),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EventEntry extends StatelessWidget {
  const _EventEntry({required this.event});

  final DisputeEvent event;

  @override
  Widget build(BuildContext context) {
    final style = _body.copyWith(height: 1.6);
    final day = DateFormat('d MMM').format(event.createdAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$day · ${event.actorName}', style: style.copyWith(fontWeight: FontWeight.w700)),
        // Written by a member or Poolr: plain text only.
        Text(event.body, style: style),
        for (final file in event.evidence)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.paperclip, size: 13, color: PoolrColors.slate),
              const SizedBox(width: 6),
              Flexible(child: Text(file, style: _k.copyWith(height: 1.6))),
            ],
          ),
      ],
    );
  }
}

class _ResponseCard extends StatefulWidget {
  const _ResponseCard({required this.dispute, required this.draft, required this.initial});

  final VendorDispute dispute;
  final String draft;
  final DisputeAction initial;

  @override
  State<_ResponseCard> createState() => _ResponseCardState();
}

class _ResponseCardState extends State<_ResponseCard> {
  late DisputeAction _action = widget.initial;
  late final _message = TextEditingController(text: widget.draft);
  bool _sent = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  void _send() {
    // Calls respond_dispute(p_action: _action.wire, p_body: _message.text) once wired.
    setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    final refund = money(widget.dispute.refundMinor, currency: widget.dispute.currency);
    final options = [
      (
        DisputeAction.refundAndClose,
        'Refund $refund and close it',
        'Fastest. Counts as resolved by you, never as a strike.',
      ),
      (DisputeAction.offer, 'Explain and offer something else', 'The member can accept or ask Poolr to decide.'),
      (DisputeAction.askPoolr, 'Ask Poolr to decide', 'Send your evidence. A reviewer decides within 5 working days.'),
    ];
    const fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
      borderSide: BorderSide(color: PoolrColors.field),
    );
    return _Card(
      title: 'Your response',
      gap: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (action, title, sub)) in options.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            _Option(
              title: title,
              subtitle: sub,
              selected: _action == action,
              onTap: _sent ? null : () => setState(() => _action = action),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 80,
            child: TextField(
              controller: _message,
              readOnly: _sent,
              expands: true,
              maxLines: null,
              textAlignVertical: TextAlignVertical.top,
              style: _body.copyWith(color: PoolrColors.navy),
              cursorColor: PoolrColors.blue,
              decoration: const InputDecoration(
                isDense: true,
                filled: true,
                fillColor: PoolrColors.white,
                contentPadding: EdgeInsets.all(12),
                border: fieldBorder,
                enabledBorder: fieldBorder,
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(10)),
                  borderSide: BorderSide(color: PoolrColors.blue, width: 1.5),
                ),
                hintText: 'Your message',
              ),
            ),
          ),
          // 12 margin plus the gap a browser leaves under an inline textarea.
          const SizedBox(height: 17),
          Semantics(
            button: true,
            enabled: !_sent,
            child: SizedBox(
              height: 44,
              child: Material(
                color: _sent ? PoolrColors.blue.withValues(alpha: 0.5) : PoolrColors.blue,
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _sent ? null : _send,
                  highlightColor: PoolrColors.deepBlue,
                  splashColor: PoolrColors.deepBlue,
                  child: Center(
                    child: Text(
                      'Send response',
                      style: PoolrType.strong.copyWith(fontSize: 15, color: PoolrColors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the three response choices: a bordered row with a radio dot.
class _Option extends StatelessWidget {
  const _Option({required this.title, required this.subtitle, required this.selected, required this.onTap});

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: onTap != null,
      label: '$title. $subtitle',
      excludeSemantics: true,
      child: Material(
        color: selected ? PoolrColors.paleBlue : PoolrColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: selected
              ? const BorderSide(color: PoolrColors.blue, width: 1.5)
              : const BorderSide(color: PoolrColors.field),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(selected ? 11.5 : 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // A browser radio: 13 wide with margins 3 top, 5 left, 3 right, then the 10 gap.
                Padding(
                  padding: const EdgeInsets.fromLTRB(5, 3, 3, 0),
                  child: _RadioDot(selected: selected),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: _body.copyWith(fontWeight: FontWeight.w700)),
                      Text(subtitle, style: _k),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RadioDot extends StatelessWidget {
  const _RadioDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 13,
      height: 13,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: PoolrColors.white,
        border: Border.all(color: selected ? PoolrColors.blue : PoolrColors.slate, width: selected ? 1.5 : 1),
      ),
      child: selected
          ? Container(
              width: 6.5,
              height: 6.5,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: PoolrColors.blue),
            )
          : null,
    );
  }
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.record});

  final VendorDisputeRecord record;

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _k),
        const SizedBox(height: 4),
        Text(value, style: PortalType.big),
      ],
    );
    final days = record.medianDaysToFix;
    return _Card(
      title: 'Your record',
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: stat('Strikes', '${record.strikes}')),
              const SizedBox(width: 12),
              Expanded(child: stat('Upheld against you', '${record.upheldRatePct}%')),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: stat('Resolved by you', '${record.resolvedByYou}')),
              const SizedBox(width: 12),
              Expanded(child: stat('Median time to fix', '$days day${days == 1 ? '' : 's'}')),
            ],
          ),
        ],
      ),
    );
  }
}

class _StrikesCard extends StatelessWidget {
  const _StrikesCard();

  static const _points = [
    'A strike only comes from a dispute Poolr upholds.',
    'Strikes 1 and 2 are warnings.',
    'From the 3rd: higher fee and a Protection Reserve for 6 months.',
    'Strikes expire after 12 clean months.',
  ];

  @override
  Widget build(BuildContext context) {
    final style = _body.copyWith(height: 1.7, color: PoolrColors.ink);
    return _Card(
      title: 'How strikes work',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final p in _points)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 18,
                  height: 14 * 1.7,
                  child: Align(
                    alignment: const Alignment(-0.25, 0.1),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: PoolrColors.ink),
                    ),
                  ),
                ),
                Expanded(child: Text(p, style: style)),
              ],
            ),
        ],
      ),
    );
  }
}

class _ClosedCard extends StatelessWidget {
  const _ClosedCard({required this.closed});

  final List<ClosedDispute> closed;

  @override
  Widget build(BuildContext context) {
    final style = _body.copyWith(height: 1.9);
    return _Card(
      title: 'Closed',
      gap: 8,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in closed)
            Text.rich(
              TextSpan(
                text: '${c.month} · ${c.title} · ',
                children: [
                  TextSpan(
                    text: c.outcome,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              style: style,
            ),
        ],
      ),
    );
  }
}
