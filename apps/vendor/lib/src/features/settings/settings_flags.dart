import 'package:material_ui/material_ui.dart';

import 'settings_data.dart';

/// A small drawn flag, the size of the flag emoji on the board. Drawn
/// rather than an emoji so it looks the same on every device.
class SettingsFlag extends StatelessWidget {
  const SettingsFlag(this.country, {super.key});

  final SellCountry country;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: CustomPaint(size: const Size(17, 12), painter: _FlagPainter(country)),
      ),
    );
  }
}

class _FlagPainter extends CustomPainter {
  const _FlagPainter(this.country);

  final SellCountry country;

  @override
  void paint(Canvas canvas, Size size) {
    switch (country) {
      case SellCountry.ie:
        final w = size.width / 3;
        canvas
          ..drawRect(Rect.fromLTWH(0, 0, w, size.height), Paint()..color = const Color(0xFF169B62))
          ..drawRect(Rect.fromLTWH(w, 0, w, size.height), Paint()..color = const Color(0xFFFFFFFF))
          ..drawRect(
            Rect.fromLTWH(2 * w, 0, size.width - 2 * w, size.height),
            Paint()..color = const Color(0xFFFF883E),
          );
      case SellCountry.gb:
        // The Union Flag on a 60 x 30 grid, stretched to the box.
        canvas
          ..save()
          ..scale(size.width / 60, size.height / 30);
        const blue = Color(0xFF012169);
        const red = Color(0xFFC8102E);
        const white = Color(0xFFFFFFFF);
        canvas.drawRect(const Rect.fromLTWH(0, 0, 60, 30), Paint()..color = blue);
        final diag = Paint()
          ..color = white
          ..strokeWidth = 6;
        canvas
          ..drawLine(Offset.zero, const Offset(60, 30), diag)
          ..drawLine(const Offset(60, 0), const Offset(0, 30), diag);
        final redDiag = Paint()
          ..color = red
          ..strokeWidth = 2;
        canvas
          ..drawLine(Offset.zero, const Offset(60, 30), redDiag)
          ..drawLine(const Offset(60, 0), const Offset(0, 30), redDiag)
          ..drawRect(const Rect.fromLTWH(25, 0, 10, 30), Paint()..color = white)
          ..drawRect(const Rect.fromLTWH(0, 10, 60, 10), Paint()..color = white)
          ..drawRect(const Rect.fromLTWH(27, 0, 6, 30), Paint()..color = red)
          ..drawRect(const Rect.fromLTWH(0, 12, 60, 6), Paint()..color = red)
          ..restore();
    }
  }

  @override
  bool shouldRepaint(_FlagPainter oldDelegate) => oldDelegate.country != country;
}
