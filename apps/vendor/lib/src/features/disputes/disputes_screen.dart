import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/async_page.dart';
import '../../common/portal_widgets.dart';
import 'disputes_data.dart';
import 'disputes_repository.dart';

/// Opens a case file's signed link.
// TODO(shared): apps/vendor has no url_launcher; once it does, default to
// `launchUrl(uri, mode: LaunchMode.externalApplication)`.
/// Hosts an evidence link may come from: Poolr's own Supabase storage only.
/// Anything else is refused, even if the server sent it.
final evidenceHostProvider = Provider<String>((ref) => Uri.parse(const PoolrSupabaseConfig.fromEnvironment().url).host);

/// Whether [uri] is a safe evidence link: https on Poolr's own storage host.
bool evidenceLinkAllowed(Uri uri, String host) => uri.scheme == 'https' && host.isNotEmpty && uri.host == host;

/// Opens a short-lived evidence link in a new tab. Overridden in tests.
final disputeEvidenceOpenerProvider = Provider<Future<void> Function(Uri)>((ref) {
  final host = ref.watch(evidenceHostProvider);
  return (uri) async {
    if (!evidenceLinkAllowed(uri, host)) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
  };
});

/// Board V7. Disputes: the open case with its timeline, the vendor's
/// response, their record, how strikes work and closed cases.
class DisputesScreen extends ConsumerWidget {
  const DisputesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage(
      value: ref.watch(disputesPageProvider),
      onRetry: () => ref.invalidate(disputesPageProvider),
      data: (data) => _DisputesBody(data: data),
    );
  }
}

class _DisputesBody extends StatelessWidget {
  const _DisputesBody({required this.data});

  final DisputesPageData data;

  @override
  Widget build(BuildContext context) {
    final count = data.open.length;
    final left = [
      for (final (i, d) in data.open.indexed) ...[
        if (i > 0) const SizedBox(height: 16),
        _CaseCard(dispute: d),
        if (d.canRespond) ...[
          const SizedBox(height: 16),
          _ResponseCard(key: ValueKey(d.id), dispute: d, draft: data.draftReply ?? '', initial: data.suggestedAction),
        ],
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
    final due = dispute.vendorReplyDue;
    final pill = dispute.status == 'escalated'
        ? 'Poolr is deciding'
        : due == null
        ? null
        : 'Reply by ${DateFormat('EEE d MMM').format(due)}';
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
              if (pill != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: PoolrColors.amberTint, borderRadius: BorderRadius.circular(99)),
                  child: Text(
                    pill,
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

class _EventEntry extends ConsumerWidget {
  const _EventEntry({required this.event});

  final DisputeEvent event;

  /// Makes a short-lived link only when the file is opened.
  Future<void> _open(WidgetRef ref, String path) async {
    try {
      final url = await ref.read(disputesRepositoryProvider).evidenceLink(path);
      await ref.read(disputeEvidenceOpenerProvider)(Uri.parse(url));
    } on PoolrRpcException {
      // Not shown on the board; the file simply doesn't open.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = _body.copyWith(height: 1.6);
    final day = DateFormat('d MMM').format(event.createdAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$day · ${event.actorName}', style: style.copyWith(fontWeight: FontWeight.w700)),
        // Written by a member or Poolr: plain text only.
        Text(event.body, style: style),
        for (final path in event.evidence)
          Semantics(
            link: true,
            child: InkWell(
              onTap: () => _open(ref, path),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(LucideIcons.paperclip, size: 13, color: PoolrColors.slate),
                  const SizedBox(width: 6),
                  // Only the file name, never the uploader's id.
                  Flexible(child: Text(path.split('/').last, style: _k.copyWith(height: 1.6))),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ResponseCard extends ConsumerStatefulWidget {
  const _ResponseCard({super.key, required this.dispute, required this.draft, required this.initial});

  final VendorDispute dispute;
  final String draft;

  /// Nothing is chosen on real data: the vendor must pick.
  final DisputeAction? initial;

  @override
  ConsumerState<_ResponseCard> createState() => _ResponseCardState();
}

class _ResponseCardState extends ConsumerState<_ResponseCard> {
  late DisputeAction? _action = widget.initial;
  late final _message = TextEditingController(text: widget.draft)..addListener(_changed);

  void _changed() => setState(() {});

  /// Send stays off until the vendor has picked an option and written something.
  bool get _ready => _action != null && _message.text.trim().isNotEmpty;
  bool _sent = false;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final action = _action;
    if (action == null) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(disputesRepositoryProvider)
          .respond(
            disputeId: widget.dispute.id,
            action: action,
            body: _message.text.trim(),
            refundMinor: widget.dispute.refundMinor,
          );
      if (!mounted) return;
      setState(() => _sent = true);
      ref.invalidate(disputesPageProvider);
    } on PoolrRpcException catch (e) {
      if (!mounted) return;
      setState(() => _error = respondErrorText(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final refundMinor = widget.dispute.refundMinor;
    final refund = refundMinor == null ? null : money(refundMinor, currency: widget.dispute.currency);
    final locked = _sent || _sending;
    final canSend = !locked && _ready;
    final options = [
      (
        DisputeAction.refundAndClose,
        refund == null ? 'Refund and close it' : 'Refund $refund and close it',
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
              onTap: locked ? null : () => setState(() => _action = action),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 80,
            child: TextField(
              controller: _message,
              readOnly: locked,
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
            enabled: canSend,
            child: SizedBox(
              height: 44,
              child: Material(
                color: canSend ? PoolrColors.blue : PoolrColors.blue.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: canSend ? _send : null,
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
          if (_error case final error?) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: PoolrType.caption.copyWith(color: PoolrColors.red, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// What to say when `respond_dispute` refuses.
String respondErrorText(PoolrRpcException e) => switch (e.code) {
  'COMMENT_HAS_PAYMENT_DETAILS' => "For your safety, comments can't include card or bank details.",
  'WRONG_STATE' => 'This case has moved on. Refresh the page to see where it is.',
  'NOT_FOUND' || 'NOT_ALLOWED' => 'Only the owner or support team can answer disputes.',
  _ => e.hint ?? "We couldn't send your response. Please try again.",
};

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
    final daysText = days == null
        ? '–'
        : '${days == days.roundToDouble() ? days.round() : days} day${days == 1 ? '' : 's'}';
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
              Expanded(child: stat('Median time to fix', daysText)),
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
          if (closed.isEmpty) Text('No closed cases yet.', style: style.copyWith(color: PoolrColors.slate)),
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
