import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart' hide DisputeEvent;
import 'package:poolr_ui/poolr_ui.dart';

import '../../auth/reauth.dart';
import '../../data/admin_api.dart';
import '../../data/admin_errors.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../../widgets/admin_ui.dart';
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

  /// The last Money and Vendor record lines, kept on screen while the next
  /// preview loads.
  DecisionPreview? _lastPreview;

  bool _sending = false;
  String? _error;

  /// Sent for a second approver (C4); the button gives way to a notice.
  bool _waitingForApprover = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(disputeCaseProvider);
    final money = ref.watch(moneyFormatProvider);

    if (!async.hasValue) {
      return AdminPage(
        children: [
          if (async.hasError)
            _LoadError(message: adminErrorMessage(async.error!), onRetry: () => ref.invalidate(disputeCaseProvider))
          else
            Text('Loading the case…', style: AdminText.k),
        ],
      );
    }
    final d = async.requireValue;
    if (d == null) {
      return AdminPage(
        children: [
          const AdminPageHeader(kicker: 'Disputes', title: 'Dispute decision', subtitle: ''),
          const SizedBox(height: 20),
          Text('No disputes are waiting for a decision.', style: AdminText.body),
        ],
      );
    }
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
          left: [
            _WhatHappened(d.events),
            _ClaudeSummary(d, fmt: fmt),
          ],
          right: [
            _decisionCard(d, fmt),
            // `approval_queue` is finance and admin only: inspectors never
            // see the card and the page never asks for it.
            if (canSeeApprovalQueue(ref.watch(staffRoleProvider))) const _ApprovalQueueCard(),
          ],
        ),
      ],
    );
  }

  Widget _decisionCard(DisputeCase d, String Function(int) fmt) {
    final outcome = _outcome ?? d.recommendedOutcome;
    final limit = ref.watch(secondApproverLimitProvider);
    final needsSecond = outcome != null && d.refundFor(outcome) > limit;

    void choose(DisputeOutcome o) {
      if (!_waitingForApprover && !_sending) {
        setState(() {
          _outcome = o;
          _error = null;
        });
      }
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
          _preview(d, outcome, fmt),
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
              onPressed: outcome == null || _sending ? null : () => _decide(d, outcome),
            ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: AdminText.k.copyWith(color: PoolrColors.red)),
          ],
        ],
      ),
    );
  }

  /// The grey box, from `dispute_decision_preview` for the chosen outcome.
  Widget _preview(DisputeCase d, DisputeOutcome? outcome, String Function(int) fmt) {
    if (outcome == null) return const _GreyBox(child: Text('Choose an outcome to see what it does.'));
    final args = (
      disputeId: d.id,
      outcome: outcome,
      refundMinor: d.refundFor(outcome),
      giveStrike: d.strikeFor(outcome),
    );
    final async = ref.watch(decisionPreviewProvider(args));
    if (async.hasValue) _lastPreview = async.value;
    if (async.hasError && !async.isLoading) {
      return _GreyBox(
        child: _LoadError(
          message: adminErrorMessage(async.error!),
          onRetry: () => ref.invalidate(decisionPreviewProvider(args)),
        ),
      );
    }
    final p = async.value ?? _lastPreview;
    if (p == null) return _GreyBox(child: Text('Working it out…', style: AdminText.k));
    return _PreviewBox(d: d, preview: p, fmt: fmt);
  }

  /// `decide_dispute`. A refund needs a fresh "Confirm it's you" (asked
  /// when the server says REAUTH_REQUIRED). A refund over the limit is
  /// recorded but waits for a second admin (C4): the server then counts
  /// less than the asked refund in `refund_minor` and adds an
  /// `approval_requests` row.
  Future<void> _decide(DisputeCase d, DisputeOutcome outcome) async {
    final repo = ref.read(disputeRepositoryProvider);
    Future<DisputeDecision> send() => repo.decide(d, outcome, _reason.text);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final decision = d.refundFor(outcome) > 0 ? await withReauth(context, ref, send) : await send();
      if (!mounted) return;
      if (decision.waitingForSecondApprover) {
        setState(() => _waitingForApprover = true);
        if (canSeeApprovalQueue(ref.read(staffRoleProvider))) ref.invalidate(approvalRequestsProvider);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Decision sent to both sides')));
        ref.invalidate(disputeCaseProvider);
        context.go(Routes.queue);
      }
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _error = adminErrorMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}

/// A plain error line with a "Try again" link.
class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(message, style: AdminText.body),
        Semantics(
          button: true,
          label: 'Try again',
          excludeSemantics: true,
          child: InkWell(
            onTap: onRetry,
            borderRadius: BorderRadius.circular(6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: PoolrSpace.tap, minWidth: PoolrSpace.tap),
              child: Center(
                widthFactor: 1,
                child: Text(
                  'Try again',
                  style: AdminText.body.copyWith(color: PoolrColors.blue, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The grey Money and Vendor record box's frame.
class _GreyBox extends StatelessWidget {
  const _GreyBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
      child: DefaultTextStyle.merge(style: AdminText.body.copyWith(fontSize: 13, height: 1.6), child: child),
    );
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

/// "Claude's summary and recommendation", from the case's staff-only `ai`
/// event. Claude's text is untrusted and shown as plain text.
class _ClaudeSummary extends StatelessWidget {
  const _ClaudeSummary(this.d, {required this.fmt});

  final DisputeCase d;
  final String Function(int) fmt;

  String _recommendation(ClaudeNote c) {
    final o = c.recommendedOutcome;
    if (o == null) return c.recommendationLine ?? '';
    final words = switch (o) {
      DisputeOutcome.upheld => 'upheld',
      DisputeOutcome.partlyUpheld => 'partly upheld',
      DisputeOutcome.notUpheld => 'not upheld',
    };
    final refund = c.recommendedRefundMinor;
    return 'Claude recommends: $words${refund == null ? '' : ', refund ${fmt(refund)}'}.';
  }

  @override
  Widget build(BuildContext context) {
    final c = d.claude;
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardTitle("Claude's summary and recommendation"),
          const SizedBox(height: 8),
          if (c == null)
            Text("Claude hasn't written a summary for this case yet.", style: AdminText.k)
          else ...[
            Text(c.summary, style: AdminText.body.copyWith(color: PoolrColors.ink, height: 1.6)),
            if (c.recommendationLine != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: PoolrColors.goodTint, borderRadius: BorderRadius.circular(12)),
                child: Text.rich(
                  TextSpan(
                    style: AdminText.body.copyWith(height: 1.5),
                    children: [
                      TextSpan(
                        text: _recommendation(c),
                        style: const TextStyle(fontWeight: FontWeight.w700, color: PoolrColors.blue),
                      ),
                      TextSpan(text: '\n${'${c.reasons} You approve or change this; Claude never decides.'.trim()}'),
                    ],
                  ),
                ),
              ),
            ],
          ],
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
      final n when p.isWarning => 'Strike $n, a warning.',
      final n => 'Strike $n.',
    };
    final bps = p.penaltyFeeBps;
    final fee = bps == null
        ? 'No fee change.'
        : 'Fee rises to ${bps % 100 == 0 ? '${bps ~/ 100}' : '${bps / 100}'}% while the penalty runs.';
    final suspended = p.suspends ? ' The vendor is suspended.' : '';
    final recordLine = 'upheld rate ${p.upheld} of ${p.pools} pools (${p.upheldRatePct}%). $strike $fee$suspended';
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
    final async = ref.watch(approvalQueueProvider);
    final money = ref.watch(moneyFormatProvider);

    // `decide_approval`. The server asks for a fresh "Confirm it's you"
    // (REAUTH_REQUIRED) on any money decision, Reject included; withReauth
    // asks only when it does.
    Future<void> decide(ApprovalRequest r, {required bool approve}) async {
      try {
        await withReauth(context, ref, () => ref.read(approvalQueueProvider.notifier).decide(r.id, approve: approve));
      } on AdminApiException catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(adminErrorMessage(e))));
        }
      }
    }

    final requests = async.value ?? const <ApprovalRequest>[];
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _CardTitle('Waiting for a second approver'),
          const SizedBox(height: 4),
          if (!async.hasValue)
            async.hasError
                ? _LoadError(
                    message: adminErrorMessage(async.error!),
                    onRetry: () => ref.invalidate(approvalRequestsProvider),
                  )
                : Text('Loading…', style: AdminText.k)
          else ...[
            for (var i = 0; i < requests.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  border: i == 0 ? null : const Border(top: BorderSide(color: PoolrColors.divider)),
                ),
                child: _ApprovalRow(
                  request: requests[i],
                  line: _line(requests[i], money.format(Money(requests[i].amountMinor, requests[i].currency))),
                  onApprove: () => decide(requests[i], approve: true),
                  onReject: () => decide(requests[i], approve: false),
                ),
              ),
            if (requests.isEmpty) Text('Nothing waiting.', style: AdminText.k),
          ],
        ],
      ),
    );
  }

  static String _line(ApprovalRequest r, String amount) {
    final you = r.isMine ? ' (you)' : '';
    return '${r.kind.label} $amount to ${r.payee} · ${r.context} · asked by ${r.requestedBy}$you';
  }
}

class _ApprovalRow extends StatelessWidget {
  const _ApprovalRow({required this.request, required this.line, required this.onApprove, required this.onReject});

  final ApprovalRequest request;
  final String line;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final Widget foot = switch (request.status) {
      ApprovalStatus.approved => const AdminPill('Approved', tone: PillTone.green),
      ApprovalStatus.rejected => const AdminPill('Rejected', tone: PillTone.red),
      // The requester and the vendor's own team never see Approve (the
      // server refuses them too: SECOND_ADMIN_REQUIRED or NOT_ALLOWED).
      ApprovalStatus.waiting when request.isMine => Text('Someone else must approve this.', style: AdminText.k),
      ApprovalStatus.waiting when request.onVendorTeam => Text(
        "You're on this vendor's team, so someone else must approve this.",
        style: AdminText.k,
      ),
      ApprovalStatus.waiting when request.kind == ApprovalKind.unknown => Text(
        'Needs review in a newer version of the portal',
        style: AdminText.k,
      ),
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
