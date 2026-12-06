import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/dates.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'pool_providers.dart';

/// Scrim behind the pledge and share sheets (boards 6 and 9b).
const sheetScrim = Color(0xFF59617A);

/// Board 6. Opens the pledge sheet over the deal page.
Future<void> showPledgeSheet(BuildContext context, DealListing listing) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: sheetScrim,
    backgroundColor: PoolrColors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => FractionallySizedBox(
      heightFactor: (844 - 96) / 844,
      child: PledgeSheet(listing: listing),
    ),
  );
}

class PledgeSheet extends ConsumerStatefulWidget {
  const PledgeSheet({super.key, required this.listing});

  final DealListing listing;

  @override
  ConsumerState<PledgeSheet> createState() => _PledgeSheetState();
}

class _PledgeSheetState extends ConsumerState<PledgeSheet> {
  var _joining = false;

  Future<void> _join(PaymentCard card) async {
    setState(() => _joining = true);
    final d = widget.listing.deal;
    try {
      final result = await ref
          .read(poolsRepositoryProvider)
          .join(dealId: d.id, poolId: widget.listing.openPool.id, paymentMethodId: card.id);
      if (!mounted) return;
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      unawaited(router.push(Routes.joined(result.poolId)));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  void _notYet() => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.notAvailableYet)));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final user = ref.watch(currentUserProvider).value;
    final card = ref.watch(defaultCardProvider).value;
    final invoiceEmail = ref.watch(invoiceEmailProvider).value;
    final d = widget.listing.deal;
    final sizes = d.tierPrices.keys.toList()..sort();
    final monthly = d.dealType == DealType.monthly;
    final bold = PoolrType.bodySm.copyWith(fontWeight: FontWeight.w700);

    final lines = <(IconData, String, String)>[
      (
        LucideIcons.clock,
        l10n.pledgeNothingTodayLead,
        l10n.pledgeNothingTodayBody(PoolrDates.ordinal(d.startAt)),
      ),
      (LucideIcons.rotateCcw, l10n.pledgeChangeMindLead, l10n.pledgeChangeMindBody),
      if (monthly && !d.term.isRolling)
        (
          LucideIcons.calendar,
          l10n.pledgeFixedLead(d.term.months!),
          l10n.pledgeFixedBody(money.format(d.priceAfter ?? d.normalPrice), 3),
        )
      else if (monthly)
        (LucideIcons.calendar, l10n.pledgeRollingLead, l10n.pledgeRollingBody(d.noticeDays, 3)),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(color: PoolrColors.field, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.pledgeJoiningAs(d.vendor.name), style: PoolrType.caption),
                    const SizedBox(height: 2),
                    Text(
                      user?.companyNumber == null
                          ? user?.businessName ?? ''
                          : l10n.pledgeBusinessLine(user!.businessName ?? '', user.companyNumber!),
                      style: PoolrType.strong.copyWith(fontSize: 15),
                    ),
                  ],
                ),
              ),
              _CloseButton(onPressed: () => Navigator.of(context).pop()),
            ],
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(monthly ? l10n.pledgeYouPay : l10n.pledgeYouPayOnce, style: PoolrType.caption),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(money.format(d.startPrice), style: PoolrType.priceXl.copyWith(fontSize: 34)),
                          if (sizes.length > 1) ...[
                            const SizedBox(width: 8),
                            Text(l10n.orLess, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
                          ],
                        ],
                      ),
                      if (sizes.length > 1) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final (i, s) in sizes.indexed)
                              _TierChip(label: l10n.tierChip(s, money.format(d.tierPrices[s]!)), on: i == 0),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                for (final (icon, lead, body) in lines)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: PoolrColors.divider)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(icon, size: 20, color: PoolrColors.blue),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: lead, style: bold),
                                TextSpan(text: body),
                              ],
                            ),
                            style: PoolrType.bodySm.copyWith(height: 1.45),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (card != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                border: Border.all(color: PoolrColors.field),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  _CardBadge(brand: card.brand),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.cardLine(card.last4), style: PoolrType.strong.copyWith(fontSize: 14)),
                        if (invoiceEmail != null) Text(l10n.vatInvoiceTo(invoiceEmail), style: PoolrType.small),
                      ],
                    ),
                  ),
                  // Changing card (14) arrives with the payments screens.
                  PoolrLink(label: l10n.change, onPressed: _notYet),
                ],
              ),
            ),
          const SizedBox(height: 12),
          PoolrButton(
            label: card == null ? l10n.noCardYet : l10n.joinPayNothing,
            height: 54,
            onPressed: _joining ? null : (card == null ? _notYet : () => _join(card)),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              text: l10n.agreePoolTermsLead,
              children: [
                TextSpan(
                  text: l10n.poolTermsLink,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: PoolrColors.blue),
                ),
              ],
            ),
            textAlign: TextAlign.center,
            style: PoolrType.small,
          ),
        ],
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.l10n.closeTooltip,
      child: Semantics(
        button: true,
        label: context.l10n.closeTooltip,
        excludeSemantics: true,
        child: Material(
          color: PoolrColors.mist,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: const SizedBox.square(dimension: 40, child: Icon(LucideIcons.x, size: 20, color: PoolrColors.navy)),
          ),
        ),
      ),
    );
  }
}

/// Round close button used by the sheets.
class SheetCloseButton extends StatelessWidget {
  const SheetCloseButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => _CloseButton(onPressed: onPressed);
}

class _TierChip extends StatelessWidget {
  const _TierChip({required this.label, required this.on});

  final String label;
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: on ? PoolrColors.blue : PoolrColors.white,
        borderRadius: BorderRadius.circular(PoolrRadius.pill),
        border: on ? null : Border.all(color: PoolrColors.field),
      ),
      child: Text(
        label,
        style: PoolrType.caption.copyWith(
          color: on ? PoolrColors.white : PoolrColors.navy,
          fontWeight: on ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
    );
  }
}

/// Small navy card-brand tile ("VISA").
class _CardBadge extends StatelessWidget {
  const _CardBadge({required this.brand});

  final String brand;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: PoolrColors.navy, borderRadius: BorderRadius.circular(6)),
      child: Text(
        brand.toUpperCase(),
        style: PoolrType.strong.copyWith(fontSize: brand.length > 4 ? 7 : 10, color: PoolrColors.white),
      ),
    );
  }
}
