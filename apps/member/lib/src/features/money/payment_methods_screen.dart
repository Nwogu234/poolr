import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/confirm_its_you.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../pools/pledge_sheet.dart' show sheetScrim;
import 'payment_methods_providers.dart';

/// Board "Payment methods". Saved cards (brand and last 4 only), their
/// expiry, the default, and which pools each card pays for. Edit, add a card.
class PaymentMethodsScreen extends ConsumerWidget {
  const PaymentMethodsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<List<PaymentMethod>>(
      value: ref.watch(paymentMethodsProvider),
      background: PoolrColors.mist,
      builder: (cards) => _PaymentMethodsBody(cards: cards),
    );
  }
}

enum _EditAction { makeDefault, remove }

class _PaymentMethodsBody extends ConsumerWidget {
  const _PaymentMethodsBody({required this.cards});

  final List<PaymentMethod> cards;

  Future<void> _edit(BuildContext context, WidgetRef ref, PaymentMethod card) async {
    final l10n = context.l10n;
    final action = await showModalBottomSheet<_EditAction>(
      context: context,
      useSafeArea: true,
      barrierColor: sheetScrim,
      backgroundColor: PoolrColors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _EditSheet(card: card),
    );
    if (action == null || !context.mounted) return;
    final repo = ref.read(paymentMethodsRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await withReauth(context, ref, switch (action) {
        _EditAction.makeDefault => () => repo.setDefault(card.id),
        _EditAction.remove => () => repo.remove(card.id),
      });
    } on Object catch (e) {
      final inUse = e.toString().contains(PaymentMethodException.cardInUse);
      messenger.showSnackBar(SnackBar(content: Text(inUse ? l10n.paymentMethodsCardInUse : l10n.somethingWentWrong)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final note = PoolrType.caption.copyWith(height: 1.45);
    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            ScreenHeader(
              title: l10n.paymentMethodsTitle,
              backTooltip: l10n.back,
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.account),
            ),
            for (final card in cards) _CardTile(card: card, onEdit: () => _edit(context, ref, card)),
            const _AddCardButton(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ExcludeSemantics(child: Icon(LucideIcons.lock, size: 18, color: PoolrColors.slate)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(l10n.paymentMethodsStoredNote, style: note)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Text(l10n.paymentMethodsRemoveNote, style: note),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Visa ·· 4242". Brand and last 4 only: never more of the card.
String cardName(BuildContext context, PaymentMethod card) {
  final l10n = context.l10n;
  final brand = switch (card.brand) {
    'visa' => l10n.paymentMethodsBrandVisa,
    'mastercard' => l10n.paymentMethodsBrandMastercard,
    'amex' => l10n.paymentMethodsBrandAmex,
    _ => l10n.paymentMethodsBrandOther,
  };
  return l10n.paymentMethodsCardLine(brand, card.last4);
}

String _expiry(PaymentMethod c) =>
    '${c.expMonth.toString().padLeft(2, '0')}/${(c.expYear % 100).toString().padLeft(2, '0')}';

class _CardTile extends ConsumerWidget {
  const _CardTile({required this.card, required this.onEdit});

  final PaymentMethod card;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final name = cardName(context, card);
    final unused = card.usedFor.isEmpty && !card.isDefault;
    return PoolrCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _BrandMark(brand: card.brand),
              const SizedBox(width: 12),
              Expanded(
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: PoolrType.strong.copyWith(fontSize: 16, height: 1.3)),
                      Text(
                        unused
                            ? l10n.paymentMethodsExpiresNotUsed(_expiry(card))
                            : l10n.paymentMethodsExpires(_expiry(card)),
                        style: PoolrType.caption.copyWith(height: 1.3),
                      ),
                    ],
                  ),
                ),
              ),
              if (card.isDefault)
                StatusPill(l10n.paymentMethodsDefault)
              else
                Semantics(
                  label: l10n.paymentMethodsEditLabel(name),
                  excludeSemantics: true,
                  button: true,
                  child: PoolrLink(label: l10n.paymentMethodsEdit, onPressed: onEdit),
                ),
            ],
          ),
          if (card.usedFor.isNotEmpty) ...[
            const SizedBox(height: 12),
            Semantics(header: true, child: Text(l10n.paymentMethodsUsedFor.toUpperCase(), style: PoolrType.label)),
            const SizedBox(height: 2),
            for (final use in card.usedFor)
              MergeSemantics(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: PoolrColors.divider)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        use.status == SeatStatus.pledged
                            ? l10n.paymentMethodsPledgeUse(use.productName)
                            : l10n.paymentMethodsPoolUse(use.productName),
                        style: _useStyle,
                      ),
                      Text(
                        use.price == null
                            ? l10n.paymentMethodsChargedWhenStarts
                            : l10n.paymentMethodsPerMonth(money.format(use.price!)),
                        style: _useStyle,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  static final _useStyle = PoolrType.bodySm.copyWith(fontSize: 13, height: 1.3, color: PoolrColors.ink);
}

/// The small brand tile ("VISA" on navy, "MC" on Mastercard orange).
class _BrandMark extends StatelessWidget {
  const _BrandMark({required this.brand});

  final String brand;

  /// The board draws the Mastercard tile in #E8590C, off the colour scheme
  /// (the card brand's own colour).
  static const _mastercard = Color(0xFFE8590C);

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (brand) {
      'visa' => ('VISA', PoolrColors.navy),
      'mastercard' => ('MC', _mastercard),
      'amex' => ('AMEX', PoolrColors.blue),
      _ => ('CARD', PoolrColors.slate),
    };
    return ExcludeSemantics(
      child: Container(
        width: 48,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        child: Text(label, style: PoolrType.strong.copyWith(fontSize: 11, color: PoolrColors.white)),
      ),
    );
  }
}

class _AddCardButton extends StatelessWidget {
  const _AddCardButton();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () => context.push(Routes.addCard),
          borderRadius: BorderRadius.circular(14),
          child: CustomPaint(
            painter: const _DashedBorderPainter(color: PoolrColors.blue, radius: 14, strokeWidth: 1.5),
            child: SizedBox(
              height: 52,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(LucideIcons.plus, size: 18, color: PoolrColors.blue),
                  const SizedBox(width: 8),
                  Text(
                    context.l10n.paymentMethodsAddCard,
                    style: PoolrType.strong.copyWith(fontSize: 15, color: PoolrColors.blue),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius, required this.strokeWidth});

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final inset = strokeWidth / 2;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, size.width - strokeWidth, size.height - strokeWidth),
      Radius.circular(radius - inset),
    );
    final dash = strokeWidth * 3;
    final gap = strokeWidth * 2;
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color || old.radius != radius || old.strokeWidth != strokeWidth;
}

/// Off-canvas: what "Edit" opens on a card that isn't the default.
class _EditSheet extends StatelessWidget {
  const _EditSheet({required this.card});

  final PaymentMethod card;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(cardName(context, card), style: PoolrType.cardTitle)),
          const SizedBox(height: 16),
          PoolrButton(
            label: l10n.paymentMethodsMakeDefault,
            variant: PoolrButtonVariant.secondary,
            onPressed: () => Navigator.pop(context, _EditAction.makeDefault),
          ),
          const SizedBox(height: 10),
          PoolrButton(
            label: l10n.paymentMethodsRemove,
            variant: PoolrButtonVariant.danger,
            onPressed: () => Navigator.pop(context, _EditAction.remove),
          ),
        ],
      ),
    );
  }
}
