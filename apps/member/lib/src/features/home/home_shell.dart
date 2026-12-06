import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import 'deals_screen.dart';

/// The three tabs: Poolr Deals, Resources, My Pools.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(bottom: false, child: shell),
      bottomNavigationBar: PoolrTabBar(
        tabs: [
          PoolrTab(label: l10n.tabDeals, icon: LucideIcons.tag),
          PoolrTab(label: l10n.tabResources, icon: LucideIcons.bookOpen),
          PoolrTab(label: l10n.tabPools, icon: LucideIcons.droplet),
        ],
        index: shell.currentIndex,
        onSelect: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
      ),
    );
  }
}

/// Stands in for Resources and My Pools until their PRs land. Not a
/// designed screen; it never ships.
class UpcomingTab extends StatelessWidget {
  const UpcomingTab({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabHeader(title: title),
        Expanded(
          child: Center(child: Text(context.l10n.comingNext, style: PoolrType.caption)),
        ),
      ],
    );
  }
}
