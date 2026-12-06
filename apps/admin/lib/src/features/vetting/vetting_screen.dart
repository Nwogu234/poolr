import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/admin_api.dart';
import '../../data/admin_errors.dart';
import '../../routes.dart';
import '../../widgets/admin_ui.dart';
import 'vetting_data.dart';

/// A2. Vetting review: Claude's checklist and summary, the category's
/// slots, and the staff decision sent to the vendor.
class VettingScreen extends ConsumerWidget {
  const VettingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (ref.watch(vettingReviewProvider)) {
      AsyncValue(:final value?) => _VettingReview(key: ValueKey(value.vendorId), review: value),
      AsyncValue(:final error?) => AdminPage(
        children: [
          Text(adminErrorMessage(error), style: AdminText.body),
          AdminLink('Try again', onPressed: () => ref.invalidate(vettingReviewProvider)),
        ],
      ),
      _ => AdminPage(children: [Text('Loading the application…', style: AdminText.k)]),
    };
  }
}

class _VettingReview extends ConsumerStatefulWidget {
  const _VettingReview({super.key, required this.review});

  final VettingReview review;

  @override
  ConsumerState<_VettingReview> createState() => _VettingReviewState();
}

class _VettingReviewState extends ConsumerState<_VettingReview> {
  VettingReview get _review => widget.review;
  late VettingDecision _decision = _review.suggestedDecision;
  late final TextEditingController _note = TextEditingController(text: _review.suggestedNote);
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _openEvidence(Evidence e) {
    // No real URLs here: once wired, this asks for a short-lived signed link.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Opens a short-lived secure link once connected')));
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    final note = _note.text.trim();
    if (_decision != VettingDecision.approve && note.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text('Add a note for ${_review.shortName} first.')));
      return;
    }
    final repo = ref.read(vettingRepositoryProvider);
    final decision = _decision;
    setState(() => _sending = true);
    try {
      switch (decision) {
        case VettingDecision.approve || VettingDecision.decline:
          await repo.decide(_review.vendorId, approve: decision == VettingDecision.approve, note: note);
        case VettingDecision.ask:
          await repo.ask(_review.vendorId, stage: _review.stage, note: note);
      }
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _sending = false);
      messenger.showSnackBar(SnackBar(content: Text(adminErrorMessage(e))));
      return;
    }
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text('Sent to ${_review.shortName}: ${decision.label}.')));
    final router = GoRouter.of(context);
    ref.invalidate(vettingReviewProvider);
    router.go(Routes.queue);
  }

  @override
  Widget build(BuildContext context) {
    final r = _review;
    return AdminPage(
      children: [
        AdminPageHeader(
          kicker: 'Vetting · ${r.businessName} · ${r.countryCode}',
          title: "Review ${r.shortName}'s application",
          subtitle:
              'Claude has checked what it can and linked its evidence. You check the rest and decide. '
              'The vendor sees their stage change straight away.',
        ),
        const SizedBox(height: 20),
        _FlexColumns(
          left: [
            AdminCard(
              title: 'Checklist',
              child: AdminTable(
                columns: const ['Check', 'Result', 'Evidence'],
                rows: [
                  for (final c in r.checks)
                    [Text(c.check), _ResultPill(c.result), _EvidenceCell(check: c, onOpen: _openEvidence)],
                ],
              ),
            ),
            AdminCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text("Claude's summary", style: AdminText.h2)),
                  const SizedBox(height: 8),
                  // Claude's text is untrusted: plain Text only.
                  Text(r.claudeSummary, style: PoolrType.bodySm.copyWith(height: 1.6, color: PoolrColors.ink)),
                  const SizedBox(height: 8),
                  Text('Claude can be wrong. Open the evidence before deciding.', style: AdminText.k),
                ],
              ),
            ),
          ],
          right: [
            switch (r.category) {
              final cat? => AdminCard(
                title: 'Category: ${cat.name}',
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'Slots used: '),
                      TextSpan(
                        text: '${cat.slotsUsed} of ${cat.maxVendors}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text:
                            '\nDemand: ${cat.searches} searches, ${cat.pledgesWaiting} pledges waiting'
                            '\nWaitlist after this: ${cat.waitlistAfter} vendors',
                      ),
                    ],
                  ),
                  style: AdminText.body.copyWith(height: 1.8),
                ),
              ),
              null => AdminCard(
                title: 'Category',
                child: Text(
                  'Not in the selected country. Choose All or ${r.countryCode} to see slots and demand.',
                  style: AdminText.body,
                ),
              ),
            },
            AdminCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(header: true, child: Text('Decision', style: AdminText.h2)),
                  const SizedBox(height: 12),
                  for (final d in VettingDecision.values) ...[
                    if (d != VettingDecision.values.first) const SizedBox(height: 10),
                    ChoiceTile<VettingDecision>(
                      value: d,
                      groupValue: _decision,
                      label: d.label,
                      onChanged: (v) => setState(() => _decision = v),
                    ),
                  ],
                  const SizedBox(height: 12),
                  AdminTextArea(controller: _note, label: 'Note to ${r.shortName}'),
                  const SizedBox(height: 12),
                  AdminPrimaryButton(label: 'Send to ${r.shortName}', onPressed: _sending ? null : _send),
                  const SizedBox(height: 8),
                  Text("They'll see this on their Vetting status page.", style: AdminText.k),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ResultPill extends StatelessWidget {
  const _ResultPill(this.result);

  final CheckResult result;

  @override
  Widget build(BuildContext context) => AdminPill(
    result.label,
    tone: switch (result) {
      CheckResult.pass => PillTone.green,
      CheckResult.youCheck => PillTone.amber,
      CheckResult.missing => PillTone.red,
    },
  );
}

/// Evidence links joined by " · ", or plain text when there are none.
class _EvidenceCell extends StatelessWidget {
  const _EvidenceCell({required this.check, required this.onOpen});

  final VettingCheck check;
  final ValueChanged<Evidence> onOpen;

  @override
  Widget build(BuildContext context) {
    if (check.evidence.isEmpty) return Text(check.note ?? '');
    final link = PoolrType.bodySm.copyWith(color: PoolrColors.blue);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < check.evidence.length; i++) ...[
          if (i > 0) Text(' · ', style: link),
          _EvidenceLink(evidence: check.evidence[i], check: check.check, onOpen: onOpen, style: link),
        ],
      ],
    );
  }
}

/// A regular-weight blue link (the board's evidence links are not bold, so
/// [AdminLink] does not fit). 44 high for tapping.
class _EvidenceLink extends StatelessWidget {
  const _EvidenceLink({required this.evidence, required this.check, required this.onOpen, required this.style});

  final Evidence evidence;
  final String check;
  final ValueChanged<Evidence> onOpen;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      label: '${evidence.label}, evidence for $check',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onOpen(evidence),
        borderRadius: BorderRadius.circular(6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PoolrSpace.tap),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text(evidence.label, style: style),
          ),
        ),
      ),
    );
  }
}

/// Two columns sized like the board's CSS (`flex: 3 1 520px` and
/// `flex: 2 1 320px`): each starts at its basis and the spare width is shared
/// 3:2, so the left column is a little wider than [TwoColumns] makes it.
/// Drops to one column when both bases do not fit.
class _FlexColumns extends StatelessWidget {
  const _FlexColumns({required this.left, required this.right});

  static const _gap = 20.0;
  static const _leftBasis = 520.0;
  static const _rightBasis = 320.0;

  final List<Widget> left;
  final List<Widget> right;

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
        final spare = c.maxWidth - _gap - _leftBasis - _rightBasis;
        if (spare < 0) return column([...left, ...right]);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: _leftBasis + spare * 3 / 5, child: column(left)),
            const SizedBox(width: _gap),
            Expanded(child: column(right)),
          ],
        );
      },
    );
  }
}
