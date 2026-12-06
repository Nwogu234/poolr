import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../auth/reauth.dart';
import '../../auth/staff_session.dart';
import '../../data/admin_api.dart';
import '../../data/admin_errors.dart';
import '../../providers.dart';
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
    if (e.isTestLogin) {
      _showTestLogin();
      return;
    }
    // Claude's own references have no file behind them. Files (storage
    // paths) are shown as names only, never as links.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text("This is Claude's note. There is no file to open.")));
  }

  /// Reveals the vendor's test login (fresh sign-in) in a dialog. The value
  /// lives only in this call and the dialog, and is gone once it closes.
  Future<void> _showTestLogin() async {
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    final repo = ref.read(vettingRepositoryProvider);
    String value;
    try {
      value = await withReauth(context, ref, () => repo.revealTestLogin(_review.vendorId));
    } on AdminApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.code == 'RATE_LIMITED'
                ? "You've seen the most test logins allowed this hour. Try again later."
                : adminErrorMessage(e),
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _TestLoginDialog(value: value),
    );
    value = '';
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    final note = _note.text.trim();
    if (_decision != VettingDecision.approve && note.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text('Add a note for ${_review.shortName} first.')));
      return;
    }
    if (_decision == VettingDecision.ask && note.length > 1000) {
      messenger.showSnackBar(const SnackBar(content: Text('Keep the note under 1,000 characters.')));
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
          await repo.ask(_review.vendorId, note: note);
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
    final role = ref.watch(staffRoleProvider);
    final showBankCheck = role == StaffRole.finance || role == StaffRole.admin;
    // A saved test login that Claude's findings do not point to still gets
    // its own control under the checklist.
    final testLoginInChecks = r.checks.any((c) => c.evidence.any((e) => e.isTestLogin));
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
                    [
                      Text(c.check),
                      _ResultPill(c.result),
                      _EvidenceCell(check: c, testLoginSaved: r.testLoginSaved, onOpen: _openEvidence),
                    ],
                ],
              ),
            ),
            if (r.testLoginSaved && !testLoginInChecks)
              AdminCard(child: AdminLink('Show test login', onPressed: _showTestLogin)),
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
            if (showBankCheck) _BankCheckCard(vendorId: r.vendorId),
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
/// Files (storage paths) and a test login that is not saved show as plain
/// names: no link is built from a path.
class _EvidenceCell extends StatelessWidget {
  const _EvidenceCell({required this.check, required this.testLoginSaved, required this.onOpen});

  final VettingCheck check;
  final bool testLoginSaved;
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
          if (check.evidence[i].path != null || (check.evidence[i].isTestLogin && !testLoginSaved))
            Text(check.evidence[i].label, style: PoolrType.bodySm.copyWith(color: PoolrColors.ink))
          else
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
      label: evidence.isTestLogin ? 'Show test login, evidence for $check' : '${evidence.label}, evidence for $check',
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

/// The vendor's test login, shown once. Untrusted text: plain, selectable.
class _TestLoginDialog extends StatelessWidget {
  const _TestLoginDialog({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Test login', style: AdminText.h2),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(value, style: AdminText.body),
          const SizedBox(height: 12),
          Text("Use it to try the product. Don't copy it into notes or messages.", style: AdminText.k),
        ],
      ),
      actions: [AdminLink('Close', onPressed: () => Navigator.of(context).pop())],
    );
  }
}

/// Bank name check (Confirmation of Payee), for finance and admin. Not on
/// the locked boards: kept small, in the cards' style. The revealed details
/// live only in this widget's state and are gone when the page closes.
class _BankCheckCard extends ConsumerStatefulWidget {
  const _BankCheckCard({required this.vendorId});

  final String vendorId;

  @override
  ConsumerState<_BankCheckCard> createState() => _BankCheckCardState();
}

class _BankCheckCardState extends ConsumerState<_BankCheckCard> {
  BankCheckStatus? _status;
  bool _statusFailed = false;
  RevealedBank? _details;
  OpenBankCheck? _open;

  /// Saving a result for the open check without showing the details again
  /// (the staff member already ran the check in the bank's app).
  bool _savingWithoutDetails = false;
  BankCheckResult? _result;
  BankCheckRecorded? _saved;
  String? _savedName;
  String? _message;
  bool _busy = false;
  final _nameReturned = TextEditingController();
  final _note = TextEditingController();

  VettingRepository get _repo => ref.read(vettingRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _details = null;
    _nameReturned.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    try {
      final s = await _repo.bankCheckStatus(widget.vendorId);
      final open = s.hasBank && s.status != 'match' ? await _repo.openBankCheck(widget.vendorId) : null;
      if (!mounted) return;
      setState(() {
        _status = s;
        _open = open;
        _statusFailed = false;
      });
    } on AdminApiException {
      if (mounted) setState(() => _statusFailed = true);
    }
  }

  void _clearDetails() {
    _details = null;
    _savingWithoutDetails = false;
    _result = null;
    _nameReturned.clear();
    _note.clear();
  }

  Future<void> _reveal() async {
    setState(() {
      _busy = true;
      _message = null;
      _saved = null;
    });
    try {
      final d = await withReauth(context, ref, () => _repo.revealBankForCheck(widget.vendorId));
      if (!mounted) return;
      setState(() {
        _details = d;
        _savingWithoutDetails = false;
      });
      await _loadStatus();
    } on AdminApiException catch (e) {
      if (mounted) {
        setState(
          () => _message = switch (e.code) {
            'RATE_LIMITED' => 'These bank details have been shown the most times allowed (3). Ask the vendor to enter their bank details again.',
            'NOT_FOUND' || 'WRONG_STATE' => e.message ?? adminErrorMessage(e),
            _ => adminErrorMessage(e),
          },
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final checkId = _details?.checkId ?? (_savingWithoutDetails ? _open?.checkId : null);
    final result = _result;
    if (checkId == null || result == null) return;
    final name = result == BankCheckResult.closeMatch ? _nameReturned.text.trim() : '';
    final note = _note.text.trim();
    if (name.length > 140 || note.length > 1000) {
      setState(() => _message = 'Keep the name under 140 characters and the note under 1,000.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final saved = await withReauth(
        context,
        ref,
        () => _repo.recordBankCheck(
          checkId,
          result: result,
          nameReturned: name.isEmpty ? null : name,
          note: note.isEmpty ? null : note,
        ),
      );
      if (!mounted) return;
      setState(() {
        _saved = saved;
        _savedName = name.isEmpty ? null : name;
        _clearDetails();
      });
      await _loadStatus();
    } on AdminApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'BANK_CHANGED' || e.code == 'WRONG_STATE') {
        setState(() {
          _message = e.code == 'BANK_CHANGED'
              ? 'The bank details changed. Start again.'
              : e.message ?? adminErrorMessage(e);
          _clearDetails();
        });
        await _loadStatus();
      } else {
        setState(() => _message = adminErrorMessage(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final details = _details;
    final saved = _saved;
    final open = _open;
    final showForm = details != null || (_savingWithoutDetails && open != null);
    final body = AdminText.body;
    return AdminCard(
      title: 'Bank name check',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (status == null)
            Text(_statusFailed ? "Couldn't load the bank check." : 'Loading…', style: AdminText.k)
          else ...[
            Text(
              status.status == 'close_match' && _savedName != null ? 'Close match: $_savedName' : status.label,
              style: body.copyWith(fontWeight: FontWeight.w700),
            ),
            if (status.hasBank)
              Text(
                [
                  if (status.bankName != null) status.bankName!,
                  if (status.last4 != null) 'account ending ${status.last4}',
                ].join(', '),
                style: AdminText.k,
              ),
            if (open != null && open.revealCount > 0 && saved == null)
              Text(
                'Details viewed ${open.revealCount} of $bankCheckMaxViews times'
                '${open.revealedBy == null ? '' : ', last by ${open.revealedBy}'}.',
                style: AdminText.k,
              ),
          ],
          if (saved != null) ...[
            const SizedBox(height: 8),
            Text(
              'Saved: ${saved.result?.label ?? 'result recorded'}${_savedName == null ? '' : ' ($_savedName)'}. '
              '${saved.payoutsAllowed ? 'Payouts are allowed.' : 'Payouts stay paused until the name matches.'}',
              style: body,
            ),
          ],
          if (!showForm && status != null && status.hasBank && status.status != 'match') ...[
            const SizedBox(height: 8),
            if (status.canReveal && (open == null || open.revealCount < bankCheckMaxViews))
              AdminLink('Show bank details to check', onPressed: _busy ? null : _reveal)
            else if (open != null && open.revealCount >= bankCheckMaxViews)
              Text(
                'These bank details have been shown the most times allowed ($bankCheckMaxViews). '
                'Save the result if you checked them, or ask the vendor to enter them again.',
                style: body,
              )
            else
              Text('Ask the vendor to enter their bank details again.', style: body),
            if (open != null && open.revealCount > 0) ...[
              const SizedBox(height: 4),
              AdminLink(
                'Already checked in the bank app? Save the result',
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _savingWithoutDetails = true;
                        _message = null;
                        _saved = null;
                      }),
              ),
            ],
          ],
          if (showForm) ...[
            if (details != null) ...[
              const SizedBox(height: 12),
              Text('Sort code: ${details.sortCodeShown}', style: body),
              Text('Account number: ${details.accountNumber}', style: body),
              Text('Payee name: ${details.payeeName}', style: body),
              if (details.companyNumber != null) Text('Company number: ${details.companyNumber}', style: body),
              const SizedBox(height: 8),
              Text(
                "Add this as a payee in Poolr's banking app using exactly this payee name. It is the company's "
                'registered name. Then note what the bank says about the name.',
                style: AdminText.k,
              ),
            ] else ...[
              const SizedBox(height: 12),
              Text('Note what the bank said about the name when you added the payee.', style: AdminText.k),
            ],
            const SizedBox(height: 12),
            for (final r in BankCheckResult.values) ...[
              if (r != BankCheckResult.values.first) const SizedBox(height: 8),
              ChoiceTile<BankCheckResult>(
                value: r,
                groupValue: _result,
                label: r.label,
                onChanged: (v) => setState(() => _result = v),
              ),
            ],
            if (_result == BankCheckResult.closeMatch) ...[
              const SizedBox(height: 12),
              Text('Name the bank returned', style: AdminText.k),
              const SizedBox(height: 4),
              AdminTextArea(controller: _nameReturned, label: 'Name the bank returned', height: 48),
            ],
            const SizedBox(height: 12),
            Text('Note (optional)', style: AdminText.k),
            const SizedBox(height: 4),
            AdminTextArea(controller: _note, label: 'Note about the bank check', height: 64),
            const SizedBox(height: 12),
            AdminPrimaryButton(label: 'Save result', onPressed: _busy || _result == null ? null : _save),
          ],
          if (_message != null) ...[
            const SizedBox(height: 8),
            Text(_message!, style: body.copyWith(color: PoolrColors.red)),
          ],
        ],
      ),
    );
  }
}
