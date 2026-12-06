import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// Uppercase label above a settings group ("MONEY", "YOUR POOLS").
class GroupLabel extends StatelessWidget {
  const GroupLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(PoolrSpace.xl, PoolrSpace.xl, PoolrSpace.xl, PoolrSpace.sm),
    child: Semantics(header: true, child: Text(text.toUpperCase(), style: PoolrType.label)),
  );
}

/// White rounded group of rows separated by hairlines (Account, Notifications).
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PoolrSpace.page),
      child: Material(
        color: PoolrColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PoolrRadius.group),
          side: const BorderSide(color: PoolrColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(height: 1), children[i]],
          ],
        ),
      ),
    );
  }
}

/// One row in a settings group: title, optional subtitle, and a trailing
/// chevron, pill or switch.
class SettingsItem extends StatelessWidget {
  const SettingsItem({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showChevron = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final trail =
        trailing ??
        (showChevron && onTap != null
            ? const Icon(LucideIcons.chevronRight, size: 18, color: PoolrColors.slate)
            : null);
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: PoolrType.bodyMd),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!, style: PoolrType.caption),
                      ],
                    ],
                  ),
                ),
                if (trail != null) ...[const SizedBox(width: PoolrSpace.md), trail],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
