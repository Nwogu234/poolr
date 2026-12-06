import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'avatars.dart';

/// The five seat dots on a deal card: filled for joined, dashed for the
/// seats still needed to start, grey for the optional seats up to 5.
class SeatDots extends StatelessWidget {
  const SeatDots({
    super.key,
    required this.joined,
    required this.startAt,
    this.maxSeats = 5,
    this.size = 16,
    this.gap = 4,
  });

  final int joined;
  final int startAt;
  final int maxSeats;
  final double size;

  /// Space between seats (4 on cards, 6 on the full-pool screen).
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$joined of $maxSeats seats taken, starts at $startAt',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < maxSeats; i++) ...[
            if (i > 0) SizedBox(width: gap),
            if (i < joined)
              _dot(PoolrColors.blue)
            else if (i < startAt)
              CustomPaint(
                size: Size.square(size),
                painter: const DashedCirclePainter(color: PoolrColors.seatOpen),
              )
            else
              _dot(PoolrColors.line),
          ],
        ],
      ),
    );
  }

  Widget _dot(Color c) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
  );
}

/// Thin rounded progress bar (deal page): share of the 5 seats taken.
class PoolProgressBar extends StatelessWidget {
  const PoolProgressBar({super.key, required this.value, this.height = 10});

  /// 0 to 1.
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(PoolrRadius.pill),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: PoolrColors.line)),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: value.clamp(0, 1),
              child: Container(
                decoration: BoxDecoration(
                  color: PoolrColors.blue,
                  borderRadius: BorderRadius.circular(PoolrRadius.pill),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Segmented seat bar on the blue pool hero (white = paying or pledged,
/// lighter = needed to start, darker = optional seats).
class HeroSeatBar extends StatelessWidget {
  const HeroSeatBar({super.key, required this.joined, required this.startAt, this.maxSeats = 5});

  final int joined;
  final int startAt;
  final int maxSeats;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$joined joined, starts at $startAt, full at $maxSeats',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < maxSeats; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: i < joined
                      ? PoolrColors.white
                      : (i < startAt ? PoolrColors.heroSeatPending : PoolrColors.heroSeatEmpty),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One price tier ("3 in / £38").
class PriceTier {
  const PriceTier({required this.label, required this.price});

  final String label;
  final String price;
}

/// The row of three tier tiles with the current tier highlighted.
class TierPrices extends StatelessWidget {
  const TierPrices({super.key, required this.tiers, required this.highlighted});

  final List<PriceTier> tiers;
  final int highlighted;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < tiers.length; i++) ...[
          if (i > 0) const SizedBox(width: PoolrSpace.sm),
          Expanded(child: _tile(tiers[i], i == highlighted)),
        ],
      ],
    );
  }

  Widget _tile(PriceTier t, bool on) {
    return Semantics(
      label: '${t.label}: ${t.price}${on ? ', current' : ''}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: on ? PoolrColors.lightBlue : null,
          borderRadius: BorderRadius.circular(PoolrRadius.md),
          border: Border.all(color: on ? PoolrColors.blue : PoolrColors.line, width: on ? 1.5 : 1),
        ),
        child: Column(
          children: [
            Text(t.label, style: PoolrType.small.copyWith(color: on ? PoolrColors.ink : PoolrColors.slate)),
            Text(
              t.price,
              style: PoolrType.strong.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: on ? PoolrColors.blue : PoolrColors.navy,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
