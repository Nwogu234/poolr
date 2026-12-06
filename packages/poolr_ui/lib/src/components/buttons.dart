import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

enum PoolrButtonVariant {
  /// Poolr blue with white text. The one main action on a screen.
  primary,

  /// White with a grey border and navy text.
  secondary,

  /// White with blue text, used on the blue pool hero.
  onBlue,

  /// Red text on white, for leaving or closing things.
  danger,

  /// White with a 1.5 blue border and blue text ("Read the full inspection report").
  outline,
}

/// Full-width button from the boards: 52 high, 14 radius, bold 16 text,
/// with an optional second line (e.g. "Join the pool" / "Free until it starts").
class PoolrButton extends StatelessWidget {
  const PoolrButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.subtitle,
    this.icon,
    this.variant = PoolrButtonVariant.primary,
    this.height = 52,
    this.expand = true,
    this.semanticLabel,
  });

  final String label;
  final String? subtitle;
  final IconData? icon;
  final VoidCallback? onPressed;
  final PoolrButtonVariant variant;
  final double height;
  final bool expand;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border, sub) = switch (variant) {
      PoolrButtonVariant.primary => (PoolrColors.blue, PoolrColors.white, null, PoolrColors.onBlueMuted),
      PoolrButtonVariant.secondary => (PoolrColors.white, PoolrColors.navy, PoolrColors.field, PoolrColors.slate),
      PoolrButtonVariant.onBlue => (PoolrColors.white, PoolrColors.blue, null, PoolrColors.slate),
      PoolrButtonVariant.danger => (PoolrColors.white, PoolrColors.red, PoolrColors.field, PoolrColors.slate),
      PoolrButtonVariant.outline => (PoolrColors.white, PoolrColors.blue, PoolrColors.blue, PoolrColors.slate),
    };
    final enabled = onPressed != null;
    final pressed = variant == PoolrButtonVariant.primary ? PoolrColors.deepBlue : PoolrColors.lightBlue;

    final child = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 8)],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: PoolrType.strong.copyWith(fontSize: height < 52 ? 15 : 16, color: fg),
              ),
            ),
          ],
        ),
        if (subtitle != null) Text(subtitle!, style: PoolrType.small.copyWith(color: sub)),
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: SizedBox(
        height: height,
        width: expand ? double.infinity : null,
        child: Material(
          color: enabled ? bg : bg.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PoolrRadius.button),
            side: border == null
                ? BorderSide.none
                : BorderSide(color: border, width: variant == PoolrButtonVariant.outline ? 1.5 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            highlightColor: pressed,
            splashColor: pressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: PoolrSpace.lg),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// The 44x44 square icon button used for Back, Share, the Inbox bell and
/// the dictate buttons.
class PoolrIconButton extends StatelessWidget {
  const PoolrIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = PoolrSpace.tap,
    this.tinted = false,
    this.muted = false,
    this.badge = false,
  });

  final IconData icon;

  /// Spoken by screen readers and shown on long-press.
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;

  /// Light-blue fill with a blue icon (mic buttons) instead of white with a border.
  final bool tinted;

  /// Mist fill and no border (back button on onboarding and web sign-up).
  final bool muted;

  /// Shows the unread dot (Inbox bell).
  final bool badge;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: SizedBox.square(
          dimension: size,
          child: Material(
            color: tinted ? PoolrColors.lightBlue : (muted ? PoolrColors.mist : PoolrColors.white),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(size >= 44 ? PoolrRadius.md : PoolrRadius.sm),
              side: tinted || muted ? BorderSide.none : const BorderSide(color: PoolrColors.field),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(icon, size: size >= 44 ? 20 : 18, color: tinted ? PoolrColors.blue : PoolrColors.navy),
                  if (badge) const Positioned(top: 9, right: 10, child: _UnreadDot()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UnreadDot extends StatelessWidget {
  const _UnreadDot();

  // The board draws this dot in #E8590C, which is off the colour scheme.
  // Waiting on a decision (docs/frontend/design-questions.md, Q1); Poolr blue meanwhile.
  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    decoration: const BoxDecoration(color: PoolrColors.blue, shape: BoxShape.circle),
  );
}

/// Bold blue text link ("See all", "Read the full report").
class PoolrLink extends StatelessWidget {
  const PoolrLink({super.key, required this.label, required this.onPressed, this.fontSize = 14});

  final String label;
  final VoidCallback? onPressed;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 24),
        child: Text(
          label,
          style: PoolrType.strong.copyWith(fontSize: fontSize, color: PoolrColors.blue),
        ),
      ),
    ),
  );
}
