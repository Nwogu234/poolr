import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/dates.dart';
import '../../common/grade.dart';
import '../../l10n.dart';
import '../../routes.dart';
import 'deal_providers.dart';

/// Board 5. The latest published inspection report, balanced: what the
/// vendor did right and where it fell short.
class ReportScreen extends ConsumerWidget {
  const ReportScreen({super.key, required this.vendorId});

  final String vendorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<InspectionReport?>(
      value: ref.watch(reportProvider(vendorId)),
      background: PoolrColors.mist,
      builder: (r) => r == null
          // Only inspected vendors link here, so a missing report is an error.
          ? AsyncPage<void>(
              value: AsyncError(StateError('No report for $vendorId'), StackTrace.empty),
              builder: (_) => const SizedBox(),
            )
          : _ReportBody(report: r, vendorShortName: ref.watch(vendorProvider(vendorId)).value?.name ?? r.vendorName),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.report, required this.vendorShortName});

  final InspectionReport report;
  final String vendorShortName;

  void _notYet(BuildContext context) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.notAvailableYet)));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final r = report;
    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  PoolrIconButton(
                    icon: LucideIcons.chevronLeft,
                    tooltip: l10n.back,
                    onPressed: () => context.canPop() ? context.pop() : context.go(Routes.vendor(r.vendorId)),
                  ),
                  const SizedBox(width: 12),
                  Text(r.vendorName, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(l10n.inspectionReport, style: PoolrType.priceLg.copyWith(height: 1.1)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.reportMeta(
                      r.quarter,
                      r.year,
                      PoolrDates.dayMonth(r.inspectedOn),
                      PoolrDates.month(r.nextDue, relativeTo: DateTime(r.nextDue.year)),
                    ),
                    style: PoolrType.caption,
                  ),
                ],
              ),
            ),
            PoolrCard(
              margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(l10n.overall, style: PoolrType.strong.copyWith(fontSize: 14))),
                      _AreaPill(grade: r.grade, label: l10n.gradeScore(stampOf(r.grade).label, r.score), large: true),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(LucideIcons.sparkles, size: 14, color: PoolrColors.slate),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l10n.aiSummary,
                                style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.slate),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(r.summary, style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _SectionTitle(l10n.didRight),
            for (final a in r.didRight) _AreaCard(area: a),
            _SectionTitle(l10n.fellShort),
            for (final a in r.fellShort) _AreaCard(area: a),
            if (r.vendorResponse != null)
              PoolrCard(
                margin: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        l10n.vendorResponse(vendorShortName),
                        style: PoolrType.cardTitle.copyWith(fontSize: 16),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '"${r.vendorResponse}"',
                      style: PoolrType.caption.copyWith(color: PoolrColors.ink, height: 1.5),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(l10n.howReportMade, style: PoolrType.strong.copyWith(fontSize: 14)),
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.howReportMadeBody, style: PoolrType.caption.copyWith(height: 1.5)),
                  // The evidence and grading pages are not designed yet.
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PoolrLink(label: l10n.seeEvidence, fontSize: 13, onPressed: () => _notYet(context)),
                      Text(' · ', style: PoolrType.caption),
                      PoolrLink(label: l10n.howGradesWork, fontSize: 13, onPressed: () => _notYet(context)),
                    ],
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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Semantics(header: true, child: Text(text, style: PoolrType.cardTitle)),
    );
  }
}

class _AreaCard extends StatelessWidget {
  const _AreaCard({required this.area});

  final InspectionArea area;

  @override
  Widget build(BuildContext context) {
    return PoolrCard(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      radius: PoolrRadius.group,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(area.name, style: PoolrType.strong.copyWith(fontSize: 15))),
              const SizedBox(width: 10),
              _AreaPill(grade: area.grade, label: stampOf(area.grade).label),
            ],
          ),
          const SizedBox(height: 8),
          Text(area.finding, style: PoolrType.caption.copyWith(color: PoolrColors.ink, height: 1.5)),
        ],
      ),
    );
  }
}

/// Grade pill without the shield, coloured by grade.
class _AreaPill extends StatelessWidget {
  const _AreaPill({required this.grade, required this.label, this.large = false});

  final Grade grade;
  final String label;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (grade) {
      Grade.outstanding => (PoolrColors.greenTint, PoolrColors.green),
      Grade.good || Grade.vetted => (PoolrColors.goodTint, PoolrColors.blue),
      Grade.requiresImprovement => (PoolrColors.amberTint, PoolrColors.amber),
      Grade.inadequate => (PoolrColors.redTint, PoolrColors.red),
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: large ? 11 : 9, vertical: large ? 5 : 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
      child: Text(
        label,
        style: PoolrType.strong.copyWith(fontSize: large ? 13 : 12, color: fg),
      ),
    );
  }
}
