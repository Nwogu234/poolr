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
import 'deal_providers.dart';

/// Board 4 (inspected vendor) and 4b (vetted, first inspection due).
class VendorScreen extends ConsumerWidget {
  const VendorScreen({super.key, required this.vendorId});

  final String vendorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<Vendor>(
      value: ref.watch(vendorProvider(vendorId)),
      background: PoolrColors.mist,
      builder: (v) => _VendorBody(vendor: v),
    );
  }
}

class _VendorBody extends ConsumerWidget {
  const _VendorBody({required this.vendor});

  final Vendor vendor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final v = vendor;
    final now = ref.watch(clockProvider)();
    final dealId = ref.watch(featuredDealProvider(v.id)).value;
    final about = [
      ?v.about,
      if (v.onPoolrSince != null) l10n.onPoolrSince(PoolrDates.monthYear(v.onPoolrSince!)),
    ].join(' ');

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: PoolrIconButton(
                  icon: LucideIcons.chevronLeft,
                  tooltip: l10n.back,
                  onPressed: () => context.canPop() ? context.pop() : context.go(Routes.deals),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  VendorLogo(name: v.name, color: Color(v.brandColor), imageUrl: v.logoUrl, size: 64, radius: 18),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(header: true, child: Text(v.legalName, style: PoolrType.priceLg)),
                        if (v.town != null && v.companyNumber != null) ...[
                          const SizedBox(height: 2),
                          Text(l10n.vendorRegistered(v.town!, v.companyNumber!), style: PoolrType.caption),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (about.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Text(about, style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.5)),
              ),
            if (v.isInspected) ..._inspected(context, v) else ..._vetted(context, v, now),
            if (!v.isInspected && dealId != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: PoolrButton(
                  label: l10n.seeVendorPool(v.name),
                  onPressed: () => context.push(Routes.deal(dealId)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _inspected(BuildContext context, Vendor v) {
    final l10n = context.l10n;
    return [
      _GradeHero(vendor: v),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _ListBox(
                  title: l10n.doesWell,
                  icon: LucideIcons.check,
                  color: PoolrColors.green,
                  items: v.doesWell,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ListBox(
                  title: l10n.needsWork,
                  icon: LucideIcons.circleAlert,
                  color: PoolrColors.amber,
                  items: v.needsWork,
                ),
              ),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: PoolrButton(
          label: l10n.readFullInspection,
          variant: PoolrButtonVariant.outline,
          height: 48,
          onPressed: () => context.push(Routes.report(v.id)),
        ),
      ),
      PoolrCard(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        title: l10n.howVetted(v.name),
        child: Column(
          children: [
            _Step(l10n.vetIdentityChecked),
            _Step(l10n.vetProduct),
            _Step(l10n.vetTerms),
            _Step(l10n.vetQuarterly),
          ],
        ),
      ),
      PoolrCard(
        title: l10n.fromMembers,
        trailing: Text(l10n.reviewsCount(v.reviewCount), style: PoolrType.caption),
        child: v.featuredReview == null
            ? Text(l10n.noReviewsYet, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.45))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 2),
                  Text(
                    '"${v.featuredReview!.quote}"',
                    style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.5),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(LucideIcons.badgeCheck, size: 13, color: PoolrColors.blue),
                      const SizedBox(width: 5),
                      Expanded(child: Text(l10n.verifiedMember(v.featuredReview!.reviewer), style: PoolrType.small)),
                    ],
                  ),
                ],
              ),
      ),
    ];
  }

  List<Widget> _vetted(BuildContext context, Vendor v, DateTime now) {
    final l10n = context.l10n;
    final due = v.firstInspectionDue == null ? '' : PoolrDates.monthYear(v.firstInspectionDue!);
    final since = v.onPoolrSince;
    final recent = since != null && now.difference(since).inDays < 7;
    return [
      Container(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: PoolrColors.white,
          borderRadius: BorderRadius.circular(PoolrRadius.hero),
          border: Border.all(color: PoolrColors.blue, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.stampTitle, style: PoolrType.medium.copyWith(fontSize: 13, color: PoolrColors.slate)),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(LucideIcons.shieldCheck, size: 32, color: PoolrColors.blue),
                const SizedBox(width: 10),
                Text(StampGrade.vetted.label, style: PoolrType.hero.copyWith(height: 1, color: PoolrColors.blue)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              recent || since == null
                  ? l10n.vettedThisWeek(v.name, due)
                  : l10n.vettedInMonth(v.name, PoolrDates.monthYear(since), due),
              style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.45),
            ),
          ],
        ),
      ),
      PoolrCard(
        title: l10n.whatVettingChecked,
        child: Column(
          children: [
            _Step(l10n.vetIdentity),
            _Step(l10n.vetProduct),
            _Step(l10n.vetTerms),
            if (due.isNotEmpty) _Step(l10n.firstInspectionDot(due), pending: true),
          ],
        ),
      ),
      Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: PoolrColors.lightBlue, borderRadius: BorderRadius.circular(PoolrRadius.card)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(LucideIcons.creditCard, size: 20, color: PoolrColors.blue),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: l10n.moneyProtectedLead,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: l10n.moneyProtectedBody(v.name)),
                  ],
                ),
                style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.45),
              ),
            ),
          ],
        ),
      ),
      PoolrCard(
        title: l10n.fromMembers,
        child: Text(l10n.noReviewsYet, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.45)),
      ),
    ];
  }
}

/// Blue Stamp of Trust panel with the grade and the four-step scale.
class _GradeHero extends StatelessWidget {
  const _GradeHero({required this.vendor});

  final Vendor vendor;

  static const _scale = [
    StampGrade.inadequate,
    StampGrade.requiresImprovement,
    StampGrade.good,
    StampGrade.outstanding,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final grade = switch (vendor.grade) {
      Grade.outstanding => StampGrade.outstanding,
      Grade.good => StampGrade.good,
      Grade.requiresImprovement => StampGrade.requiresImprovement,
      _ => StampGrade.inadequate,
    };
    final level = _scale.indexOf(grade) + 1;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: PoolrColors.blue, borderRadius: BorderRadius.circular(PoolrRadius.hero)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (vendor.lastInspected != null)
            Text(
              l10n.stampInspectedHeader(PoolrDates.monthYear(vendor.lastInspected!)),
              style: PoolrType.medium.copyWith(fontSize: 13, color: PoolrColors.onBlueMuted),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(LucideIcons.shieldCheck, size: 34, color: PoolrColors.white),
              const SizedBox(width: 10),
              Text(grade.label, style: PoolrType.priceXl.copyWith(fontSize: 34, color: PoolrColors.white)),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: l10n.gradeOfFour(level),
            excludeSemantics: true,
            child: Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: i < level ? PoolrColors.white : PoolrColors.heroSeatPending,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final g in _scale)
                  Text(g.label, style: PoolrType.small.copyWith(fontSize: 11, color: PoolrColors.onBlueMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ListBox extends StatelessWidget {
  const _ListBox({required this.title, required this.icon, required this.color, required this.items});

  final String title;
  final IconData icon;
  final Color color;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final style = PoolrType.caption.copyWith(color: PoolrColors.ink, height: 1.5);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        borderRadius: BorderRadius.circular(PoolrRadius.group),
        border: Border.all(color: PoolrColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Text(title, style: PoolrType.strong.copyWith(fontSize: 13, color: color)),
            ],
          ),
          const SizedBox(height: 8),
          for (final item in items)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 16, child: Text('•', style: style)),
                Expanded(child: Text(item, style: style)),
              ],
            ),
        ],
      ),
    );
  }
}

/// A vetting step with a green tick, or a grey clock while pending.
class _Step extends StatelessWidget {
  const _Step(this.text, {this.pending = false});

  final String text;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(
            pending ? LucideIcons.clock : LucideIcons.circleCheck,
            size: 20,
            color: pending ? PoolrColors.seatOpen : PoolrColors.green,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: PoolrType.bodySm.copyWith(color: pending ? PoolrColors.slate : null)),
          ),
        ],
      ),
    );
  }
}
