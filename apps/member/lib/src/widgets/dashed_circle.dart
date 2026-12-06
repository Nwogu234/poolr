import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

/// An open seat: a dashed circle.
class DashedCircle extends StatelessWidget {
  const DashedCircle({super.key, required this.size, this.color = PoolrColors.seatOpen});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: DashedCirclePainter(color: color),
  );
}
