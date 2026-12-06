import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// White card with a 1px Line border and 18 radius: the main building
/// block of every member screen.
class PoolrCard extends StatelessWidget {
  const PoolrCard({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.padding = const EdgeInsets.all(PoolrSpace.lg),
    this.margin = const EdgeInsets.fromLTRB(PoolrSpace.page, PoolrSpace.md, PoolrSpace.page, 0),
    this.onTap,
    this.color = PoolrColors.white,
    this.borderColor = PoolrColors.line,
    this.radius = PoolrRadius.card,
  });

  final Widget child;
  final String? title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final content = title == null
        ? child
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Semantics(header: true, child: Text(title!, style: PoolrType.cardTitle)),
                  ),
                  ?trailing,
                ],
              ),
              const SizedBox(height: 10),
              child,
            ],
          );
    return Padding(
      padding: margin,
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: borderColor == null ? BorderSide.none : BorderSide(color: borderColor!),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: content),
        ),
      ),
    );
  }
}

/// A label and value on one line, separated from the row above by a
/// hairline ("The terms, up front").
class TermRow extends StatelessWidget {
  const TermRow({super.key, required this.label, required this.value, this.first = false});

  final String label;
  final String value;

  /// Hides the hairline above the first row.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final labelStyle = PoolrType.bodySm.copyWith(color: PoolrColors.slate);
    final valueStyle = PoolrType.strong.copyWith(fontSize: 14);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          border: first ? null : const Border(top: BorderSide(color: PoolrColors.divider)),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Like the boards' flex row: when the two don't fit on one line,
            // both shrink in proportion to their natural widths.
            final scale = MediaQuery.textScalerOf(context);
            double natural(String t, TextStyle s) => (TextPainter(
              text: TextSpan(text: t, style: s),
              textDirection: TextDirection.ltr,
              textScaler: scale,
            )..layout()).width;
            const gap = PoolrSpace.md;
            final l = natural(label, labelStyle);
            final v = natural(value, valueStyle);
            final available = constraints.maxWidth - gap;
            final fits = l + v <= available;
            final labelWidth = (l - (l + v - available) * l / (l + v)).clamp(0.0, l);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (fits)
                  Text(label, style: labelStyle)
                else
                  SizedBox(
                    width: labelWidth.ceilToDouble(),
                    child: Text(label, style: labelStyle),
                  ),
                const SizedBox(width: gap),
                Expanded(
                  child: Text(value, textAlign: TextAlign.right, style: valueStyle),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A plus or minus point from an inspection ("+ 9 in 10 pool members renewed").
class PointLine extends StatelessWidget {
  const PointLine({super.key, required this.text, required this.positive});

  final String text;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${positive ? 'Strength' : 'Weakness'}: $text',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 14,
            child: Text(
              positive ? '+' : '−',
              style: PoolrType.strong.copyWith(fontSize: 14, color: positive ? PoolrColors.green : PoolrColors.amber),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: PoolrType.bodySm)),
        ],
      ),
    );
  }
}

/// Soft tinted notice box (e.g. amber "Kettle & Co is leaving", light-blue tips).
class NoticeBox extends StatelessWidget {
  const NoticeBox({super.key, required this.child, this.tone = NoticeTone.info, this.margin = EdgeInsets.zero});

  final Widget child;
  final NoticeTone tone;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      NoticeTone.info => (PoolrColors.lightBlue, PoolrColors.navy),
      NoticeTone.warning => (PoolrColors.amberTint, PoolrColors.amberInk),
      NoticeTone.success => (PoolrColors.greenTint, PoolrColors.green),
      NoticeTone.problem => (PoolrColors.redTint, PoolrColors.red),
    };
    return Padding(
      padding: margin,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: DefaultTextStyle.merge(
          style: PoolrType.bodySm.copyWith(color: fg, height: 1.45),
          child: child,
        ),
      ),
    );
  }
}

enum NoticeTone { info, warning, success, problem }
