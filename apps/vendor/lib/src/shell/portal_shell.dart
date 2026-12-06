import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../providers.dart';
import '../routes.dart';

/// Below this width the portal uses the phone layout: no sidebar, and
/// Today, Pools, Payouts and More at the bottom (boards M2 and M3).
const phoneBreakpoint = 760.0;

bool isPhone(BuildContext context) => MediaQuery.sizeOf(context).width < phoneBreakpoint;

class _NavItem {
  const _NavItem(this.label, this.route);
  final String label;
  final String route;
}

const _sidebar = [
  _NavItem('Dashboard', Routes.dashboard),
  _NavItem('Deals and pricing', Routes.deal),
  _NavItem('Pools and members', Routes.pools),
  _NavItem('Payouts', Routes.payouts),
  _NavItem('Inspections', Routes.inspections),
  _NavItem('Disputes', Routes.disputes),
  _NavItem('Vetting status', Routes.vetting),
  _NavItem('Settings', Routes.settings),
];

/// Phone tabs. "More" opens Settings, as on board M2.
const _tabs = [
  (PoolrTab(label: 'Today', icon: LucideIcons.house), Routes.today),
  (PoolrTab(label: 'Pools', icon: LucideIcons.droplet), Routes.pools),
  (PoolrTab(label: 'Payouts', icon: LucideIcons.banknote), Routes.payouts),
  (PoolrTab(label: 'More', icon: LucideIcons.menu), Routes.settings),
];

/// The frame around every signed-in vendor page: the navy sidebar on a
/// computer (boards V1 to V8), the bottom tab bar on a phone.
class PortalShell extends StatelessWidget {
  const PortalShell({super.key, required this.location, required this.child});

  /// The current address, to highlight the sidebar item or tab.
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (isPhone(context)) {
      final index = _tabs.indexWhere((t) => location.startsWith(t.$2));
      return Scaffold(
        backgroundColor: PoolrColors.white,
        body: SafeArea(bottom: false, child: child),
        bottomNavigationBar: PoolrTabBar(
          tabs: [for (final t in _tabs) t.$1],
          index: index < 0 ? 0 : index,
          onSelect: (i) => context.go(_tabs[i].$2),
        ),
      );
    }
    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Sidebar(location: location),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.location});

  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(vendorIdentityProvider);
    return Semantics(
      container: true,
      label: 'Vendor portal',
      explicitChildNodes: true,
      child: Container(
        width: 241,
        color: PoolrColors.navy,
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.asset('assets/brand/poolr_mark.png', package: 'poolr_ui', width: 32, height: 32),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Poolr for vendors',
                      style: PoolrType.cardTitle.copyWith(
                        color: PoolrColors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.31,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            for (final item in _sidebar) ...[
              _SidebarLink(item: item, selected: location.startsWith(item.route)),
              const SizedBox(height: 4),
            ],
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 0, 0),
              child: Text(
                '${me.businessName} · ${me.country} · ${me.currency}',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: PoolrType.small.copyWith(color: PoolrColors.faint),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarLink extends StatelessWidget {
  const _SidebarLink({required this.item, required this.selected});

  final _NavItem item;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      link: true,
      child: Material(
        color: selected ? PoolrColors.ink : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => context.go(item.route),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              item.label,
              style: PoolrType.bodySm.copyWith(
                height: 1.3,
                color: selected ? PoolrColors.white : PoolrColors.onNavyMuted,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
