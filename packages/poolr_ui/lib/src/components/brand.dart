import 'package:flutter/widgets.dart';

/// The Poolr wordmark, as used at the top of the home screen (28 high).
class PoolrWordmark extends StatelessWidget {
  const PoolrWordmark({super.key, this.height = 28});

  final double height;

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/brand/poolr_wordmark.png', package: 'poolr_ui', height: height, semanticLabel: 'Poolr');
}

/// The app icon: the water-drop "o", white on Poolr blue.
class PoolrAppIcon extends StatelessWidget {
  const PoolrAppIcon({super.key, this.size = 56, this.radius = 14});

  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: Image.asset(
      'assets/brand/poolr_app_icon.png',
      package: 'poolr_ui',
      width: size,
      height: size,
      semanticLabel: 'Poolr',
    ),
  );
}
