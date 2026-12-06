import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart' hide DisputeEvent;
import 'package:poolr_ui/poolr_ui.dart';

import '../../providers.dart';
import '../../routes.dart';
import '../../widgets/admin_ui.dart';
import '../../widgets/confirm_its_you.dart';
import 'dispute_data.dart';

/// A4. Dispute decision: both sides' evidence, Claude's summary, and the
/// decision that moves the held money.
class DisputeScreen extends ConsumerStatefulWidget {
  const DisputeScreen({super.key});

  @override
  ConsumerState<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends ConsumerState<DisputeScreen> {
  final _reason = TextEditingController();
  DisputeOutcome? _outcome;

  /// Sent for a second approver (C4); the button gives way to a notice.
  bool _waitingForApprover = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(disputeProvider);
    final money = ref.watch(moneyFormatProvider);
    String fmt(int minor) => money.format(Money(minor, d.currency));

    return AdminPage(
      children: [
        AdminPageHeader(
          kicker: 'Disputes · ${d.country}',
          title: '${d.memberName} vs ${d.vendorName}',
          subtitle: d.summary,
        ),
        const SizedBox(height: 20),
        _FlexColumns(
          left: [_WhatHappened(d.events), _ClaudeSummary(d)],
          right: [_decisionCard(d, fmt), const _ApprovalQueueCard()],
        ),
      ],
    );
  }

  Widget _decisionCard(DisputeCase d, String Function(int) fmt) {
    final outcome = _outcome ?? d.recommendedOutcome;
    final preview = DecisionPreview.of(d, outcome);
    final limit = ref.watch(secondApproverLimitProvider);
    final needsSecond = preview.refundMinor > limit || preview.releasedMinor > limit;

    void choose(DisputeOutcome o) {
      if (!_waitingForApprover) setState(() => _outcome = o);
    }

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardTitle('Decision'),
          const SizedBox(height: 12),
          for (final (o, label) in [
            (DisputeOutcome.upheld, 'Upheld · refund ${fmt(d.refundFor(DisputeOutcome.upheld))}'),
            (DisputeOutcome.partlyUpheld, 'Partly upheld · refund ${fmt(d.refundFor(DisputeOutcome.partlyUpheld))}'),
            (DisputeOutcome.notUpheld, 'Not upheld · release ${fmt(d.releaseFor(DisputeOutcome.notUpheld))}'),
          ]) ...[
            if (o != DisputeOutcome.upheld) const SizedBox(height: 10),
            ChoiceTile<DisputeOutcome>(value: o, groupValue: outcome, label: label, onChanged: choose),
          ],
          const SizedBox(height: 12),
          _PreviewBox(d: d, preview: preview, fmt: fmt),
          const SizedBox(height: 12),
          Theme(
            data: Theme.of(context).copyWith(
              inputDecorationTheme: Theme.of(context).inputDecorationTheme
                  .copyWith(hintStyle: AdminText.body.copyWith(color: PoolrColors.slate)),
            ),
            child: AdminTextArea(
              controller: _reason,
              label: 'Reason sent to both sides',
              hint: 'Reason sent to both sides…',
              height: 70,
            ),
          ),
          const SizedBox(height: 12),
          if (_waitingForApprover)
            const NoticeBox(
              tone: NoticeTone.warning,
              child: Text('Waiting for a second approver', style: TextStyle(fontWeight: FontWeight.w700)),
            )
          else
            AdminPrimaryButton(
              label: needsSecond ? 'Send for second approval' : 'Approve and send',
              onPressed: () => needsSecond ? _sendForApproval(d, preview, limit) : _approve(),
            ),
        ],
      ),
    );
  }

  /// `decide_dispute`. Under the limit it settles straight away.
  void _approve() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Decision sent to both sides')));
    context.go(Routes.queue);
  }

  /// `decide_dispute` over the limit: the server records the decision and
  /// waits for a second admin (C4). Each amount over the limit joins the
  /// approval queue; the requester can never approve it
  /// (SECOND_ADMIN_REQUIRED).
  void _sendForApproval(DisputeCase d, DecisionPreview p, int limit) {
    final staff = ref.read(staffUserProvider);
    final queue = ref.read(approvalQueueProvider.notifier);
    ApprovalRequest request(ApprovalKind kind, int minor, String payee) => ApprovalRequest(
      id: '${d.id}_${kind.name}',
      kind: kind,
      amountMinor: minor,
      currency: d.currency,
      payee: payee,
      context: '${d.vendorName} dispute',
      requestedById: staff.id,
      requestedByName: staff.name,
    );
    if (p.refundMinor > limit) queue.add(request(ApprovalKind.refund, p.refundMinor, d.memberName));
    if (p.releasedMinor > limit) queue.add(request(ApprovalKind.release, p.releasedMinor, d.vendorName));
    setState(() => _waitingForApprover = true);
  }
}

/// The board's two columns as CSS lays them out (`flex: 3 1 520px` and
/// `flex: 2 1 320px`): each starts at its basis and shares the spare width
/// 3:2. The shared [TwoColumns] splits the whole width 3:2, which makes the
/// left column 15px narrower than the board and wraps a timeline line.
class _FlexColumns extends StatelessWidget {
  const _FlexColumns({required this.left, required this.right});

  final List<Widget> left;
  final List<Widget> right;

  static const _gap = 20.0;

  static Widget _column(List<Widget> items) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(height: 16), items[i]],
    ],
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 520 + 320 + _gap) return TwoColumns(left: left, right: right, gap: _gap);
        final spare = c.maxWidth - _gap - 520 - 320;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 520 + spare * 3 / 5, child: _column(left)),
            const SizedBox(width: _gap),
            Expanded(child: _column(right)),
          ],
        );
      },
    );
  }
}

/// Bricolage 18 card title with the gap under it set by the caller.
class _CardTitle extends StatelessWidget {
  const _CardTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(header: true, child: Text(text, style: AdminText.h2));
}

/// "What happened": the case timeline with a grey line down the left.
class _WhatHappened extends StatelessWidget {
  const _WhatHappened(this.events);

  final List<DisputeEvent> events;

  // A line with an attachment is 44 high (the tap area) instead of 22.4,
  // so it eats into the 10 gap either side.
  static const _lineHeight = 14 * 1.6;
  static const _overflow = (PoolrSpace.tap - _lineHeight) / 2;

  @override
  Widget build(BuildContext context) {
    double spill(DisputeEvent e) => e.attachment == null ? 0 : _overflow;
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardTitle('What happened'),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(left: 16),
            decoration: const BoxDecoration(
              border: Border(left: BorderSide(color: PoolrColors.line, width: 2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < events.length; i++) ...[
                  if (i > 0) SizedBox(height: (10 - spill(events[i - 1]) - spill(events[i])).clamp(0, 10).toDouble()),
                  _EventLine(events[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EventLine extends StatelessWidget {
  const _EventLine(this.e);

  final DisputeEvent e;

  @override
  Widget build(BuildContext context) {
    final style = AdminText.body.copyWith(height: 1.6);
    // Messages from either side are untrusted: plain text only.
    final body = e.quoted ? '"${e.body}"' : e.body;
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(
            text: '${e.date} · ${e.who}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: ' · $body'),
          if (e.attachment != null) ...[
            const TextSpan(text: ' '),
            WidgetSpan(alignment: PlaceholderAlignment.middle, child: _AttachmentLink(e.attachment!)),
          ],
        ],
      ),
    );
  }
}

/// "📎 emails.pdf". No URL in the app: once wired, a tap asks for a
/// short-lived signed link.
class _AttachmentLink extends StatelessWidget {
  const _AttachmentLink(this.file);

  final DisputeAttachment file;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      link: true,
      label: 'Open ${file.name}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () =>
            ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('Opens a short-lived secure link once connected'))),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PoolrSpace.tap, minWidth: PoolrSpace.tap),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.paperclip, size: 13, color: PoolrColors.slate),
              const SizedBox(width: 4),
              Text(file.name, style: AdminText.k),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Claude's summary and recommendation". Claude's text is untrusted and
/// shown as plain text.
class _ClaudeSummary extends StatelessWidget {
  const _ClaudeSummary(this.d);

  final DisputeCase d;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardTitle("Claude's summary and recommendation"),
          const SizedBox(height: 8),
          Text(d.aiSummary, style: AdminText.body.copyWith(color: PoolrColors.ink, height: 1.6)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: PoolrColors.goodTint, borderRadius: BorderRadius.circular(12)),
            child: Text.rich(
              TextSpan(
                style: AdminText.body.copyWith(height: 1.5),
                children: [
                  TextSpan(
                    text: d.aiRecommendation,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: PoolrColors.blue),
                  ),
                  TextSpan(text: '\n${d.aiReasons}'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The grey Money and Vendor record box (`dispute_decision_preview`).
class _PreviewBox extends StatelessWidget {
  const _PreviewBox({required this.d, required this.preview, required this.fmt});

  final DisputeCase d;
  final DecisionPreview preview;
  final String Function(int) fmt;

  @override
  Widget build(BuildContext context) {
    final p = preview;
    final moneyLine = switch ((p.refundMinor, p.releasedMinor)) {
      (0, final r) => 'Nothing back to ${d.memberName}. ${fmt(r)} released to ${d.vendorName}.',
      (final b, 0) => '${fmt(b)} back to ${d.memberName} from the hold. Nothing released to ${d.vendorName}.',
      (final b, final r) => '${fmt(b)} back to ${d.memberName} from the hold. ${fmt(r)} released to ${d.vendorName}.',
    };
    final strike = switch (p.strikeNumber) {
      null => 'No strike.',
      1 => 'Strike 1, a warning.',
      final n => 'Strike $n.',
    };
    final recordLine = 'upheld rate ${p.upheld} of ${p.pools} pools (${p.upheldRatePct}%). $strike No fee change.';
    const bold = TextStyle(fontWeight: FontWeight.w700);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
      child: Text.rich(
        TextSpan(
          style: AdminText.body.copyWith(fontSize: 13, height: 1.6),
          children: [
            const TextSpan(text: 'Money:', style: bold),
            TextSpan(text: ' $moneyLine\n'),
            const TextSpan(text: 'Vendor record:', style: bold),
            TextSpan(text: ' $recordLine'),
          ],
        ),
      ),
    );
  }
}

/// "Waiting for a second approver" (approved extra C4, not on the board):
/// refunds and payout releases over the limit, approved by a second admin.
class _ApprovalQueueCard extends ConsumerWidget {
  const _ApprovalQueueCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(approvalQueueProvider);
    final staff = ref.watch(staffUserProvider);
    final money = ref.watch(moneyFormatProvider);

    Future<void> approve(ApprovalRequest r) async {
      // A fresh email code before money moves (C5).
      if (!await confirmItsYou(context, email: staff.email)) return;
      ref.read(approvalQueueProvider.notifier).decide(r.id, approve: true);
    }

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardTitle('Waiting for a second approver'),
          const SizedBox(height: 4),
          for (var i = 0; i < requests.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                border: i == 0 ? null : const Border(top: BorderSide(color: PoolrColors.divider)),
              ),
              child: _ApprovalRow(
                request: requests[i],
                line: _line(requests[i], money.format(Money(requests[i].amountMinor, requests[i].currency)), staff.id),
                canApprove: requests[i].canBeApprovedBy(staff.id),
                onApprove: () => approve(requests[i]),
                onReject: () => ref.read(approvalQueueProvider.notifier).decide(requests[i].id, approve: false),
              ),
            ),
          if (requests.isEmpty) Text('Nothing waiting.', style: AdminText.k),
        ],
      ),
    );
  }

  static String _line(ApprovalRequest r, String amount, String staffId) {
    final you = r.requestedById == staffId ? ' (you)' : '';
    return '${r.kind.label} $amount to ${r.payee} · ${r.context} · asked by ${r.requestedByName}$you';
  }
}

class _ApprovalRow extends StatelessWidget {
  const _ApprovalRow({
    required this.request,
    required this.line,
    required this.canApprove,
    required this.onApprove,
    required this.onReject,
  });

  final ApprovalRequest request;
  final String line;
  final bool canApprove;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final Widget foot = switch (request.status) {
      ApprovalStatus.approved => const AdminPill('Approved', tone: PillTone.green),
      ApprovalStatus.rejected => const AdminPill('Rejected', tone: PillTone.red),
      // The requester and the vendor's own team never see Approve
      // (the server refuses them with SECOND_ADMIN_REQUIRED).
      ApprovalStatus.waiting when !canApprove => Text('Someone else must approve this.', style: AdminText.k),
      ApprovalStatus.waiting => Wrap(
        spacing: 8,
        children: [
          _SmallAction(label: 'Approve', semanticLabel: 'Approve: $line', filled: true, onTap: onApprove),
          _SmallAction(label: 'Reject', semanticLabel: 'Reject: $line', filled: false, onTap: onReject),
        ],
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(line, style: AdminText.body.copyWith(height: 1.5)),
        const SizedBox(height: 4),
        ConstrainedBox(constraints: const BoxConstraints(minHeight: 20), child: foot),
      ],
    );
  }
}

/// Small Approve / Reject button: drawn 32 high, tap area 44.
class _SmallAction extends StatelessWidget {
  const _SmallAction({required this.label, required this.semanticLabel, required this.filled, required this.onTap});

  final String label;
  final String semanticLabel;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PoolrSpace.tap, minWidth: PoolrSpace.tap),
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: filled ? PoolrColors.blue : PoolrColors.white,
                borderRadius: BorderRadius.circular(10),
                border: filled ? null : Border.all(color: PoolrColors.field),
              ),
              child: Text(
                label,
                style: PoolrType.strong.copyWith(fontSize: 14, color: filled ? PoolrColors.white : PoolrColors.navy),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
