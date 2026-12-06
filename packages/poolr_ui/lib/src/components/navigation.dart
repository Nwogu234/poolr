import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'buttons.dart';

/// One destination in the bottom tab bar.
class PoolrTab {
  const PoolrTab({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

/// The bottom tab bar of the member app (and vendor portal on a phone).
/// 76 high on the boards, including the home-indicator space.
class PoolrTabBar extends StatelessWidget {
  const PoolrTabBar({super.key, required this.tabs, required this.index, required this.onSelect});

  final List<PoolrTab> tabs;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        height: 68 + (bottom > 8 ? bottom : 8),
        padding: EdgeInsets.only(bottom: bottom > 8 ? bottom : 8),
        decoration: const BoxDecoration(
          color: PoolrColors.white,
          border: Border(top: BorderSide(color: PoolrColors.line)),
        ),
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Expanded(
                child: Semantics(
                  selected: i == index,
                  button: true,
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(tabs[i].icon, size: 22, color: i == index ? PoolrColors.blue : PoolrColors.slate),
                        const SizedBox(height: 4),
                        Text(
                          tabs[i].label,
                          style: PoolrType.small.copyWith(
                            fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                            color: i == index ? PoolrColors.blue : PoolrColors.slate,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Header with a back button, a title and an optional subtitle and
/// trailing action ("Payflow pool / Started by ...").
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.backTooltip = 'Back',
    this.trailing,
    this.titleStyle,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final String backTooltip;
  final Widget? trailing;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final back = onBack ?? (Navigator.canPop(context) ? () => Navigator.maybePop(context) : null);
    return Padding(
      padding: const EdgeInsets.fromLTRB(PoolrSpace.lg, PoolrSpace.lg, PoolrSpace.lg, 0),
      child: Row(
        children: [
          if (back != null) ...[
            PoolrIconButton(icon: LucideIcons.chevronLeft, tooltip: backTooltip, onPressed: back),
            const SizedBox(width: PoolrSpace.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(header: true, child: Text(title, style: titleStyle ?? PoolrType.screenTitle)),
                if (subtitle != null) Text(subtitle!, style: PoolrType.caption),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// White bar pinned to the bottom of a screen holding its main action.
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child, this.bordered = true});

  final Widget child;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(PoolrSpace.lg, PoolrSpace.md, PoolrSpace.lg, 18 + bottom),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        border: bordered ? const Border(top: BorderSide(color: PoolrColors.line)) : null,
      ),
      child: child,
    );
  }
}
