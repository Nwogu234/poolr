import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/dates.dart';
import '../../common/speech.dart';
import '../../data/problems/evidence_storage.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'report_problem_providers.dart';

/// A proof file refused for its size or type (on the phone or before upload).
bool _isRefusedProof(String code) => code == EvidenceRejected.tooLarge || code == EvidenceRejected.wrongType;

/// Board "Report a problem" (DisputeNew). Which pool, what went wrong, what
/// happened (typed or spoken), proof, and what would put it right. Sent to
/// the vendor and Poolr with `report_problem`.
class ReportProblemScreen extends ConsumerWidget {
  const ReportProblemScreen({super.key, required this.poolId});

  final String poolId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<List<ReportablePool>>(
      background: PoolrColors.mist,
      value: ref.watch(reportablePoolsProvider),
      builder: (pools) => _ReportBody(pools: pools, poolId: poolId),
    );
  }
}

class _ReportBody extends ConsumerStatefulWidget {
  const _ReportBody({required this.pools, required this.poolId});

  final List<ReportablePool> pools;
  final String poolId;

  @override
  ConsumerState<_ReportBody> createState() => _ReportBodyState();
}

class _ReportBodyState extends ConsumerState<_ReportBody> {
  final _details = TextEditingController();
  ReportablePool? _pool;
  ProblemCategory? _category;
  ProblemFix? _fix;
  String? _termsNote;
  final _evidence = <({String name, String path})>[];
  bool _uploading = false;
  bool _sending = false;
  bool _listening = false;
  String _spokenBase = '';
  Timer? _debounce;
  var _noteRequest = 0;
  // Read once here, because ref can't be used in dispose.
  late final SpeechService _speech;

  @override
  void initState() {
    super.initState();
    _speech = ref.read(speechServiceProvider);
    for (final p in widget.pools) {
      if (p.poolId == widget.poolId) _pool = p;
    }
    _details.addListener(_detailsChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    if (_listening) unawaited(_speech.stop());
    _details.dispose();
    super.dispose();
  }

  bool get _canSend =>
      _pool != null && _category != null && _fix != null && _details.text.trim().isNotEmpty && !_uploading && !_sending;

  void _detailsChanged() {
    setState(() {}); // The send button depends on the text.
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _refreshTermsNote);
  }

  /// Asks which agreed pool term backs this problem up, if any.
  Future<void> _refreshTermsNote() async {
    final pool = _pool;
    final category = _category;
    final text = _details.text.trim();
    final request = ++_noteRequest;
    final note = pool == null || category == null || text.isEmpty
        ? null
        : await ref.read(reportProblemRepositoryProvider).termsNote(pool.seatId, category, text);
    if (mounted && request == _noteRequest) setState(() => _termsNote = note);
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final unavailable = context.l10n.micUnavailable;
    _spokenBase = _details.text.trim();
    setState(() => _listening = true);
    final ok = await _speech.start(
      onWords: (words, done) {
        if (!mounted) return;
        _details.text = [_spokenBase, words].where((s) => s.isNotEmpty).join(' ');
        if (done) setState(() => _listening = false);
      },
    );
    if (!ok && mounted) {
      setState(() => _listening = false);
      messenger.showSnackBar(SnackBar(content: Text(unavailable)));
    }
  }

  Future<void> _addProof() async {
    final userId = ref.read(currentUserProvider).value?.id;
    if (userId == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final notSent = context.l10n.reportProblemNotSent;
    final refused = context.l10n.reportProblemProofRefused;
    final List<EvidenceFile> files;
    try {
      files = await ref.read(evidencePickerProvider).pick();
    } on ReportProblemException {
      messenger.showSnackBar(SnackBar(content: Text(refused)));
      return;
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(notSent)));
      return;
    }
    if (files.isEmpty || !mounted) return;
    setState(() => _uploading = true);
    final repo = ref.read(reportProblemRepositoryProvider);
    try {
      for (final f in files.take(10 - _evidence.length)) {
        final path = await repo.uploadEvidence(userId: userId, file: f);
        // Only ever send paths in the member's own folder.
        if (!EvidencePaths.isOwn(userId, path)) continue;
        if (mounted) setState(() => _evidence.add((name: f.name, path: path)));
      }
    } on ReportProblemException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_isRefusedProof(e.code) ? refused : notSent)));
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(notSent)));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _send() async {
    final pool = _pool!;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() => _sending = true);
    try {
      final result = await ref
          .read(reportProblemRepositoryProvider)
          .report(
            seatId: pool.seatId,
            category: _category!,
            details: _details.text.trim(),
            wantedFix: _fix!,
            evidencePaths: [for (final e in _evidence) e.path],
          );
      messenger.showSnackBar(SnackBar(content: Text(l10n.reportProblemSent(pool.vendorName, result.caseNumber))));
      router.go(Routes.disputes);
    } on ReportProblemException catch (e) {
      final message = switch (e.code) {
        ReportProblemException.hasPaymentDetails => l10n.commentHasPaymentDetails,
        ReportProblemException.rateLimited => l10n.reportProblemRateLimited,
        ReportProblemException.wrongState => l10n.reportProblemAlreadyOpen,
        _ => l10n.reportProblemNotSent,
      };
      messenger.showSnackBar(SnackBar(content: Text(message)));
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(l10n.reportProblemNotSent)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _changePool() async {
    final picked = await showModalBottomSheet<ReportablePool>(
      context: context,
      backgroundColor: PoolrColors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => _PoolPicker(pools: widget.pools, selected: _pool),
    );
    if (picked == null || !mounted || picked.seatId == _pool?.seatId) return;
    setState(() {
      _pool = picked;
      _termsNote = null;
    });
    unawaited(_refreshTermsNote());
  }

  void _close() => context.canPop() ? context.pop() : context.go(Routes.disputes);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pool = _pool;
    final categories = [
      (ProblemCategory.notAsDescribed, l10n.reportProblemNotAsDescribed),
      (ProblemCategory.notDelivered, l10n.reportProblemNotDelivered),
      (ProblemCategory.chargedWrongly, l10n.reportProblemChargedWrongly),
      (ProblemCategory.poorSupport, l10n.reportProblemPoorSupport),
      (ProblemCategory.somethingElse, l10n.reportProblemSomethingElse),
    ];
    final fixes = [
      (ProblemFix.giveWhatPromised, l10n.reportProblemGiveWhatPromised),
      (ProblemFix.refundThisMonth, l10n.reportProblemRefundThisMonth),
      (ProblemFix.leaveFree, l10n.reportProblemLeaveFree),
    ];

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  PoolrIconButton(icon: LucideIcons.x, tooltip: l10n.closeTooltip, onPressed: _close),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(header: true, child: Text(l10n.reportProblemTitle, style: PoolrType.heading)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: pool == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          l10n.reportProblemNotReportable,
                          textAlign: TextAlign.center,
                          style: PoolrType.bodyMd.copyWith(color: PoolrColors.ink),
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Question(l10n.reportProblemWhichPool),
                          _PoolCard(pool: pool, onChange: widget.pools.length > 1 ? _changePool : null),
                          _Question(l10n.reportProblemWhatWentWrong),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final (c, label) in categories)
                                  _Pill(
                                    label: label,
                                    selected: _category == c,
                                    onTap: () {
                                      setState(() => _category = c);
                                      unawaited(_refreshTermsNote());
                                    },
                                  ),
                              ],
                            ),
                          ),
                          _Question(l10n.reportProblemTellUs),
                          _DetailsBox(controller: _details, listening: _listening, onMic: _toggleMic),
                          if (_termsNote case final note?) _TermsNote(note),
                          _Question(l10n.reportProblemAddProof),
                          _ProofButton(label: l10n.reportProblemAddProofButton, onTap: _uploading ? null : _addProof),
                          for (final e in _evidence)
                            _EvidenceRow(
                              name: e.name,
                              removeLabel: l10n.reportProblemRemoveFile(e.name),
                              onRemove: () => setState(() => _evidence.remove(e)),
                            ),
                          _Question(l10n.reportProblemPutRight),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final (f, label) in fixes) ...[
                                  if (f != fixes.first.$1) const SizedBox(height: 8),
                                  _Pill(label: label, selected: _fix == f, onTap: () => setState(() => _fix = f)),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            if (pool != null)
              BottomActionBar(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PoolrButton(label: l10n.reportProblemSend(pool.vendorName), onPressed: _canSend ? _send : null),
                    const SizedBox(height: 7),
                    Text(
                      l10n.reportProblemReplyNote(pool.vendorName, pool.vendorReplyWorkingDays),
                      textAlign: TextAlign.center,
                      style: PoolrType.small,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The bold question above each part of the form.
class _Question extends StatelessWidget {
  const _Question(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: Semantics(header: true, child: Text(text, style: PoolrType.strong.copyWith(fontSize: 15))),
    );
  }
}

class _PoolCard extends StatelessWidget {
  const _PoolCard({required this.pool, required this.onChange});

  final ReportablePool pool;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PoolrColors.blue, width: 1.5),
      ),
      child: Row(
        children: [
          VendorLogo(name: pool.vendorName, color: Color(pool.vendorBrandColor), size: 36),
          const SizedBox(width: 12),
          Expanded(child: _PoolText(pool: pool)),
          if (onChange != null) PoolrLink(label: l10n.change, onPressed: onChange),
        ],
      ),
    );
  }
}

class _PoolText extends ConsumerWidget {
  const _PoolText({required this.pool});

  final ReportablePool pool;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final price = ref.watch(moneyFormatProvider).format(pool.price);
    final started = pool.startedAt;
    final line = started == null
        ? l10n.reportProblemPoolPrice(price)
        : l10n.reportProblemPoolLine(price, PoolrDates.month(started, relativeTo: ref.watch(clockProvider)()));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(pool.vendorName, style: PoolrType.strong.copyWith(fontSize: 16)),
        Text(line, style: PoolrType.small.copyWith(fontWeight: FontWeight.w500)),
      ],
    );
  }
}

/// A choice from the board: grey outline, or blue when chosen.
class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? PoolrColors.lightBlue : PoolrColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? PoolrColors.blue : PoolrColors.field, width: selected ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(
              label,
              style: PoolrType.bodySm.copyWith(
                color: selected ? PoolrColors.blue : PoolrColors.ink,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailsBox extends StatelessWidget {
  const _DetailsBox({required this.controller, required this.listening, required this.onMic});

  final TextEditingController controller;
  final bool listening;
  final VoidCallback onMic;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PoolrColors.field),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: null,
              maxLength: 4000,
              keyboardType: TextInputType.multiline,
              style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.45),
              decoration: const InputDecoration(
                isCollapsed: true,
                filled: false,
                counterText: '',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                semanticCounterText: '',
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text(l10n.reportProblemTypeOrSpeak, style: PoolrType.small)),
              if (listening)
                Material(
                  color: PoolrColors.blue,
                  borderRadius: BorderRadius.circular(10),
                  child: IconButton(
                    tooltip: l10n.reportProblemSpeak,
                    isSelected: true,
                    constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                    padding: EdgeInsets.zero,
                    onPressed: onMic,
                    icon: const Icon(LucideIcons.mic, size: 18, color: PoolrColors.white),
                  ),
                )
              else
                PoolrIconButton(
                  icon: LucideIcons.mic,
                  tooltip: l10n.reportProblemSpeak,
                  tinted: true,
                  size: 40,
                  onPressed: onMic,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Green: the agreed pool terms back the member up.
class _TermsNote extends StatelessWidget {
  const _TermsNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: PoolrColors.greenTint, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(LucideIcons.check, size: 18, color: PoolrColors.green),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: PoolrType.caption.copyWith(color: PoolrColors.green, height: 1.45)),
          ),
        ],
      ),
    );
  }
}

class _ProofButton extends StatelessWidget {
  const _ProofButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Semantics(
        button: true,
        child: CustomPaint(
          painter: const _DashedBorderPainter(),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 48,
                child: Center(
                  child: Text(label, style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.ink)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The 1.5px dashed outline of "Add screenshots or emails".
class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = PoolrColors.seatOpen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.75, 0.75, size.width - 1.5, size.height - 1.5),
      const Radius.circular(12),
    );
    final path = Path()..addRRect(rect);
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) => false;
}

/// An attached file, by its own name, with a way to take it off.
class _EvidenceRow extends StatelessWidget {
  const _EvidenceRow({required this.name, required this.removeLabel, required this.onRemove});

  final String name;
  final String removeLabel;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          color: PoolrColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: PoolrColors.field),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.paperclip, size: 16, color: PoolrColors.slate),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PoolrType.bodySm.copyWith(color: PoolrColors.ink),
              ),
            ),
            IconButton(
              tooltip: removeLabel,
              onPressed: onRemove,
              icon: const Icon(LucideIcons.x, size: 18, color: PoolrColors.slate),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Change": the member's other pools they can report on.
class _PoolPicker extends StatelessWidget {
  const _PoolPicker({required this.pools, required this.selected});

  final List<ReportablePool> pools;
  final ReportablePool? selected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text(l10n.reportProblemWhichPool, style: PoolrType.cardTitle)),
            const SizedBox(height: 8),
            for (final p in pools)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.pop(context, p),
                child: Semantics(
                  selected: p.seatId == selected?.seatId,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        VendorLogo(name: p.vendorName, color: Color(p.vendorBrandColor), size: 36),
                        const SizedBox(width: 12),
                        Expanded(child: _PoolText(pool: p)),
                        if (p.seatId == selected?.seatId)
                          const Icon(LucideIcons.check, size: 18, color: PoolrColors.blue),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
