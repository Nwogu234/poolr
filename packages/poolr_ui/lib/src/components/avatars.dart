import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/typography.dart';

/// Round initials avatar for a business or person ("BD", "AO").
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.initials,
    this.size = 34,
    this.background = PoolrColors.lightBlue,
    this.foreground = PoolrColors.blue,
    this.open = false,
  });

  /// An empty seat: dashed outline, no initials.
  const InitialsAvatar.openSeat({super.key, this.size = 34})
    : initials = '',
      background = Colors.transparent,
      foreground = PoolrColors.seatOpen,
      open = true;

  final String initials;
  final double size;
  final Color background;
  final Color foreground;
  final bool open;

  @override
  Widget build(BuildContext context) {
    if (open) {
      return Semantics(
        label: 'Open seat',
        child: CustomPaint(
          size: Size.square(size),
          painter: DashedCirclePainter(color: foreground),
        ),
      );
    }
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Text(
          initials,
          style: PoolrType.strong.copyWith(fontSize: size * 0.35, color: foreground),
        ),
      ),
    );
  }
}

/// A vendor's logo tile. Until vendors upload logos, it shows the first
/// letter on the vendor's brand colour, as on the boards.
class VendorLogo extends StatelessWidget {
  const VendorLogo({
    super.key,
    required this.name,
    this.color = PoolrColors.navy,
    this.size = 46,
    this.imageUrl,
    this.radius,
  });

  final String name;
  final Color color;
  final double size;
  final String? imageUrl;

  /// Corner radius; by default 16 from 60px, 12 from 44px, else 10.
  final double? radius;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius ?? (size >= 60 ? 16 : (size >= 44 ? 12 : 10)));
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: r,
        child: Container(
          width: size,
          height: size,
          color: color,
          alignment: Alignment.center,
          child: imageUrl != null
              ? Image.network(imageUrl!, width: size, height: size, fit: BoxFit.cover)
              : Text(
                  name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                  style: PoolrType.priceLg.copyWith(fontSize: size * 0.43, color: PoolrColors.white),
                ),
        ),
      ),
    );
  }
}

/// Paints the dashed circle used for open seats.
class DashedCirclePainter extends CustomPainter {
  const DashedCirclePainter({required this.color, this.strokeWidth = 2, this.dashes = 10});

  final Color color;
  final double strokeWidth;
  final int dashes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final rect = Rect.fromLTWH(strokeWidth / 2, strokeWidth / 2, size.width - strokeWidth, size.height - strokeWidth);
    const full = 2 * 3.141592653589793;
    final step = full / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * step, step * 0.6, false, paint);
    }
  }

  @override
  bool shouldRepaint(DashedCirclePainter old) => old.color != color || old.strokeWidth != strokeWidth;
}
