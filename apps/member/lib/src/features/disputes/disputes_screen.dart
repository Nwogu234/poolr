import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/dates.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'disputes_providers.dart';

/// Board "Problems and disputes". Open cases with a progress tracker
/// (reported, vendor replied, Poolr reviewing, decision), settled cases with
/// their outcome, and "Report a problem". All case text is plain text.
class DisputesScreen extends ConsumerWidget {
  const DisputesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<List<Dispute>>(
      background: PoolrColors.mist,
      value: ref.watch(disputesProvider),
      builder: (disputes) => _DisputesBody(disputes: disputes),
    );
  }
}

class _DisputesBody extends ConsumerWidget {
  const _DisputesBody({required this.disputes});

  final List<Dispute> disputes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final open = disputes.where((d) => !d.status.isSettled).toList();
    final settled = disputes.where((d) => d.status.isSettled).toList();
    final reportPoolId = ref.watch(reportProblemPoolIdProvider).value;

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  ScreenHeader(
                    title: l10n.disputesTitle,
                    titleStyle: PoolrType.heading,
                    backTooltip: l10n.back,
                    onBack: () => context.canPop() ? context.pop() : context.go(Routes.account),
                  ),
                  if (disputes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                      child: Text(l10n.disputesEmpty, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
                    ),
                  if (open.isNotEmpty) ...[
                    _Label(l10n.disputesOpen),
                    for (final (i, d) in open.indexed)
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, i == 0 ? 0 : 12, 16, 0),
                        child: _OpenCase(dispute: d),
                      ),
                  ],
                  if (settled.isNotEmpty) ...[
                    _Label(l10n.disputesSettled),
                    for (final (i, d) in settled.indexed)
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, i == 0 ? 0 : 12, 16, 0),
                        child: _SettledCase(dispute: d),
                      ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
            BottomActionBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PoolrButton(
                    label: l10n.disputesReportCta,
                    onPressed: reportPoolId == null ? null : () => context.push(Routes.reportProblem(reportPoolId)),
                  ),
                  const SizedBox(height: 7),
                  Text(l10n.disputesTryVendorFirst, textAlign: TextAlign.center, style: PoolrType.small),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Uppercase group label ("OPEN", "SETTLED").
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Semantics(header: true, child: Text(text.toUpperCase(), style: PoolrType.label)),
    );
  }
}

class _OpenCase extends ConsumerWidget {
  const _OpenCase({required this.dispute});

  final Dispute dispute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final d = dispute;
    final vendor = d.vendorName;
    final (status, tone) = switch (d.status) {
      DisputeStatus.escalated => (l10n.disputesStatusReviewing, PillTone.amber),
      DisputeStatus.vendorReplied => (l10n.disputesStatusReplied(vendor), PillTone.blue),
      _ => (l10n.disputesStatusWaiting, PillTone.amber),
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        borderRadius: BorderRadius.circular(PoolrRadius.card),
        border: Border.all(color: PoolrColors.blue, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PoolrType.strong.copyWith(fontSize: 16, height: 1.3),
                    ),
                    Text(l10n.disputesCaseLine(vendor, d.caseNumber), style: PoolrType.caption.copyWith(height: 1.3)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              StatusPill(status, tone: tone),
            ],
          ),
          const SizedBox(height: 14),
          _Tracker(dispute: d),
          if (d.paymentHeld) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: PoolrColors.lightBlue, borderRadius: BorderRadius.circular(12)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(LucideIcons.lock, size: 18, color: PoolrColors.blue),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.disputesHeld(vendor),
                      style: PoolrType.caption.copyWith(color: PoolrColors.ink, height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _CardAction(
                  label: l10n.disputesAddEvidence,
                  // Picking files needs a picker package; uploads go to
                  // '<user id>/<file>' and then add_dispute_message.
                  onTap: () =>
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.notAvailableYet))),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _CardAction(label: l10n.disputesMessage, onTap: () => _showMessageSheet(context, d)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _StepState { done, current, pending }

/// The four-step progress tracker: reported, vendor replied, Poolr
/// reviewing, decision.
class _Tracker extends ConsumerWidget {
  const _Tracker({required this.dispute});

  final Dispute dispute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final d = dispute;
    final vendor = d.vendorName;
    final reply = d.vendorReply;
    final escalated = d.status == DisputeStatus.escalated;

    final reported = [
      PoolrDates.dayMonthShort(d.openedAt),
      if (d.evidence.isNotEmpty) l10n.disputesScreenshots(d.evidence.length),
    ].join(' · ');

    final steps = <(_StepState, String, String?)>[
      (_StepState.done, l10n.disputesStepReported, reported),
      if (reply != null)
        (
          _StepState.done,
          l10n.disputesStepReplied(vendor),
          '${PoolrDates.dayMonthShort(reply.createdAt)} · "${reply.body}"',
        )
      else if (escalated)
        (_StepState.done, l10n.disputesStepNoReply(vendor), null)
      else
        (
          _StepState.current,
          l10n.disputesStepWaiting(vendor),
          d.vendorReplyDue == null ? null : l10n.disputesReplyBy(PoolrDates.dayMonth(d.vendorReplyDue!)),
        ),
      if (escalated)
        (
          _StepState.current,
          l10n.disputesStepReviewing,
          d.decideBy == null ? null : l10n.disputesDecideBy(PoolrDates.dayMonth(d.decideBy!)),
        )
      else
        (_StepState.pending, l10n.disputesStepPoolrReview, null),
      (_StepState.pending, l10n.disputesStepDecision, null),
    ];

    return Column(
      children: [
        for (final (i, (state, title, sub)) in steps.indexed)
          _Step(state: state, title: title, sub: sub, last: i == steps.length - 1),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.state, required this.title, required this.sub, required this.last});

  final _StepState state;
  final String title;
  final String? sub;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final dot = switch (state) {
      _StepState.done => const BoxDecoration(color: PoolrColors.green, shape: BoxShape.circle),
      _StepState.current => const BoxDecoration(
        color: PoolrColors.blue,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: PoolrColors.heroCircleB, spreadRadius: 4)],
      ),
      _StepState.pending => BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: PoolrColors.toggleOff, width: 2),
      ),
    };
    final style = PoolrType.bodySm.copyWith(height: 1.4);
    return MergeSemantics(
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 22,
              child: Column(
                children: [
                  const SizedBox(height: 3),
                  Container(width: 14, height: 14, decoration: dot),
                  if (!last)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        color: PoolrColors.field,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: style.copyWith(
                        fontWeight: FontWeight.w700,
                        color: state == _StepState.pending ? PoolrColors.slate : PoolrColors.navy,
                      ),
                    ),
                    if (sub != null) Text(sub!, style: PoolrType.small.copyWith(height: 1.3)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Add evidence" / "Message": 44 high, grey border, blue text.
class _CardAction extends StatelessWidget {
  const _CardAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: SizedBox(
        height: 44,
        child: Material(
          color: PoolrColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PoolrRadius.md),
            side: const BorderSide(color: PoolrColors.field),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: Text(label, style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.blue)),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettledCase extends ConsumerWidget {
  const _SettledCase({required this.dispute});

  final Dispute dispute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final d = dispute;
    final money = ref.watch(moneyFormatProvider);
    final refund = d.refund;
    final (pill, tone) = switch (d.status) {
      DisputeStatus.withdrawn => (l10n.disputesWithdrawn, PillTone.neutral),
      _ when refund != null && !refund.isZero => (l10n.disputesRefunded(money.format(refund)), PillTone.green),
      _ => (l10n.disputesClosed, PillTone.neutral),
    };
    final settledAt = d.decidedAt;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        borderRadius: BorderRadius.circular(PoolrRadius.card),
        border: Border.all(color: PoolrColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.details,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PoolrType.strong.copyWith(fontSize: 16, height: 1.3),
                ),
                Text(
                  settledAt == null
                      ? d.vendorName
                      : l10n.disputesSettledLine(d.vendorName, PoolrDates.dayMonthShort(settledAt)),
                  style: PoolrType.caption.copyWith(height: 1.3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          StatusPill(pill, tone: tone),
        ],
      ),
    );
  }
}

Future<void> _showMessageSheet(BuildContext context, Dispute dispute) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PoolrColors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _MessageSheet(dispute: dispute),
  );
}

/// Plain message to the vendor and Poolr on a case (`add_dispute_message`).
class _MessageSheet extends ConsumerStatefulWidget {
  const _MessageSheet({required this.dispute});

  final Dispute dispute;

  @override
  ConsumerState<_MessageSheet> createState() => _MessageSheetState();
}

class _MessageSheetState extends ConsumerState<_MessageSheet> {
  final _body = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = context.l10n;
    final text = _body.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(disputesRepositoryProvider).addMessage(widget.dispute.id, text);
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(l10n.disputesMessageSent)));
    } on DisputeException catch (e) {
      setState(
        () => _error = switch (e.code) {
          DisputeException.hasPaymentDetails => l10n.commentHasPaymentDetails,
          _ => l10n.somethingWentWrong,
        },
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.disputesMessageTitle(widget.dispute.caseNumber), style: PoolrType.cardTitle),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _body,
            minLines: 3,
            maxLines: 6,
            style: PoolrType.bodyMd,
            decoration: InputDecoration(hintText: l10n.disputesMessageHint),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: PoolrType.caption.copyWith(color: PoolrColors.red)),
          ],
          const SizedBox(height: 14),
          PoolrButton(label: l10n.send, onPressed: _sending ? null : _send),
        ],
      ),
    );
  }
}
