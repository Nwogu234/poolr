import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/grade.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../onboarding/onboarding_controller.dart';

final poolPreviewProvider = FutureProvider.autoDispose.family<PoolPreview, String>(
  (ref, slug) => ref.watch(poolPreviewRepositoryProvider).preview(slug),
);

/// Board 1. The page a shared pool link opens on the web, no app needed.
class InviteScreen extends ConsumerWidget {
  const InviteScreen({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(poolPreviewProvider(slug));
    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: preview.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(context.l10n.linkNotFound, textAlign: TextAlign.center, style: PoolrType.bodyMd),
          ),
        ),
        data: (p) => _InviteBody(preview: p),
      ),
    );
  }
}

class _InviteBody extends ConsumerWidget {
  const _InviteBody({required this.preview});

  final PoolPreview preview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final d = preview.deal;
    final first = preview.inviterLabel;
    final tiers = d.tierPrices.keys.toList()..sort();
    final current = tiers.indexWhere((s) => s >= preview.seatsNow + 1);
    final term = d.term.isRolling ? l10n.termRolling : l10n.termFixed(d.term.months!);

    return Center(
      child: ConstrainedBox(
        // The page is designed for phones; on a desktop browser it stays phone-width.
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  // Blue header: who invited you.
                  Container(
                    color: PoolrColors.blue,
                    padding: EdgeInsets.fromLTRB(22, 22 + MediaQuery.paddingOf(context).top, 22, 26),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const PoolrWordmark(height: 22, white: true),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            InitialsAvatar(initials: preview.inviterInitials, size: 48),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: preview.inviterName ?? preview.inviterFirstName ?? preview.inviterBusiness,
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    TextSpan(
                                      text:
                                          '\n${[if (preview.inviterName != null || preview.inviterFirstName != null) preview.inviterBusiness, ?preview.inviterTown].join(', ')}',
                                      style: const TextStyle(color: PoolrColors.onBlueMuted),
                                    ),
                                  ],
                                ),
                                style: PoolrType.bodySm.copyWith(color: PoolrColors.white, height: 1.35),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Semantics(
                          header: true,
                          child: Text(
                            preview.inviterName == null && preview.inviterFirstName != null
                                ? l10n.invitedYouFromTitle(first, preview.inviterBusiness, d.vendor.name)
                                : l10n.invitedYouTitle(first, d.vendor.name),
                            style: PoolrType.title.copyWith(fontSize: 29, height: 1.08, color: PoolrColors.white),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.invitedYouSub(first, d.vendor.name),
                          style: PoolrType.bodyMd.copyWith(color: const Color(0xFFE4EBFA), height: 1.45),
                        ),
                      ],
                    ),
                  ),
                  // How a pool works.
                  Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(header: true, child: Text(l10n.howAPoolWorks, style: PoolrType.section)),
                        const SizedBox(height: 14),
                        NumberedStep(number: 1, child: _boldLead(l10n.invStep1Bold, l10n.invStep1)),
                        const SizedBox(height: 14),
                        NumberedStep(number: 2, child: _boldLead(l10n.invStep2Bold(d.startAt), l10n.invStep2)),
                        const SizedBox(height: 14),
                        NumberedStep(number: 3, child: _boldLead(l10n.invStep3Bold, l10n.invStep3(d.maxSeats))),
                      ],
                    ),
                  ),
                  // Vendor card with tier prices.
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: PoolrColors.line),
                        borderRadius: BorderRadius.circular(PoolrRadius.card),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                VendorLogo(
                                  name: d.vendor.name,
                                  color: Color(d.vendor.brandColor),
                                  imageUrl: d.vendor.logoUrl,
                                  size: 44,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(d.vendor.name, style: PoolrType.strong.copyWith(fontSize: 16)),
                                      Text(d.vendor.tagline, style: PoolrType.caption),
                                    ],
                                  ),
                                ),
                                GradeBadge(stampOf(d.vendor.grade)),
                              ],
                            ),
                          ),
                          Container(
                            decoration: const BoxDecoration(
                              border: Border(top: BorderSide(color: PoolrColors.divider)),
                            ),
                            child: IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (var i = 0; i < tiers.length; i++)
                                    Expanded(
                                      child: _TierCell(
                                        label: l10n.tierBusinesses(tiers[i]),
                                        price: money.format(d.tierPrices[tiers[i]]!),
                                        highlighted: i == (current < 0 ? 0 : current),
                                        leftBorder: i > 0,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: const BoxDecoration(
                              border: Border(top: BorderSide(color: PoolrColors.divider)),
                            ),
                            child: Text(
                              l10n.invitePriceNote(money.format(d.normalPrice), term),
                              style: PoolrType.caption.copyWith(height: 1.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Who's in so far.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(header: true, child: Text(l10n.whosInSoFar, style: PoolrType.cardTitle)),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            InitialsAvatar(
                              initials: preview.inviterInitials,
                              background: PoolrColors.avatarBlue,
                              foreground: PoolrColors.navy,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  text: preview.seatsNow <= 1
                                      ? l10n.justInviterSoFar(first)
                                      : l10n.businessesInSoFar(preview.seatsNow),
                                  children: [
                                    TextSpan(
                                      text: l10n.joinAndStarts(preview.moreAfterYou),
                                      style: const TextStyle(fontWeight: FontWeight.w700, color: PoolrColors.blue),
                                    ),
                                  ],
                                ),
                                style: PoolrType.bodySm.copyWith(height: 1.4),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(22, 12, 22, 18 + MediaQuery.paddingOf(context).bottom),
              decoration: const BoxDecoration(
                color: PoolrColors.white,
                border: Border(top: BorderSide(color: PoolrColors.line)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PoolrButton(
                    label: l10n.joinThisPoolFree,
                    onPressed: () {
                      ref.read(onboardingProvider.notifier).start(EntryPath.webInvite, inviteSlug: preview.shareSlug);
                      context.push(Routes.inviteJoin(preview.shareSlug));
                    },
                  ),
                  const SizedBox(height: 7),
                  Text(l10n.noChargeUntil(d.startAt), style: PoolrType.small, textAlign: TextAlign.center),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _boldLead(String bold, String rest) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: bold,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        TextSpan(text: rest),
      ],
    ),
  );
}

class _TierCell extends StatelessWidget {
  const _TierCell({required this.label, required this.price, required this.highlighted, required this.leftBorder});

  final String label;
  final String price;
  final bool highlighted;
  final bool leftBorder;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $price',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: highlighted ? PoolrColors.lightBlue : null,
          border: leftBorder ? const Border(left: BorderSide(color: PoolrColors.divider)) : null,
        ),
        child: Column(
          children: [
            Text(label, style: PoolrType.small.copyWith(color: highlighted ? PoolrColors.ink : PoolrColors.slate)),
            Text(
              price,
              style: PoolrType.priceLg.copyWith(fontSize: 20, color: highlighted ? PoolrColors.blue : PoolrColors.navy),
            ),
          ],
        ),
      ),
    );
  }
}
