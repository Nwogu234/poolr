import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

enum PoolrChipStyle {
  /// Filters (category chips, feed filters): navy when selected.
  filter,

  /// Choices the member makes (onboarding interests, staff size): blue when selected.
  choice,
}

/// Rounded chip used for filters and choices. Behaves as a toggle button
/// for screen readers.
class PoolrChip extends StatelessWidget {
  const PoolrChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.style = PoolrChipStyle.filter,
    this.showCheck = false,
  });

  final String label;

  /// Prefixes a tick when selected (onboarding interests, board O5).
  final bool showCheck;
  final bool selected;
  final VoidCallback? onTap;
  final PoolrChipStyle style;

  @override
  Widget build(BuildContext context) {
    final on = style == PoolrChipStyle.filter ? PoolrColors.navy : PoolrColors.blue;
    final big = style == PoolrChipStyle.choice;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? on : PoolrColors.white,
        shape: StadiumBorder(side: BorderSide(color: selected ? on : PoolrColors.field)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: big ? 10 : 8),
              child: Text(
                selected && showCheck ? '✓ $label' : label,
                semanticsLabel: label,
                style: PoolrType.bodySm.copyWith(
                  fontSize: big ? 14 : 13,
                  fontWeight: selected && big ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? PoolrColors.white : PoolrColors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontally scrolling row of filter chips with single selection.
class ChipRow extends StatelessWidget {
  const ChipRow({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: PoolrSpace.xl, vertical: 14),
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: PoolrSpace.sm),
            PoolrChip(label: labels[i], selected: i == selected, onTap: () => onSelected(i)),
          ],
        ],
      ),
    );
  }
}
