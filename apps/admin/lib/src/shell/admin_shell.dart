import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../auth/admin_auth_repository.dart';
import '../features/queue/queue_data.dart';
import '../providers.dart';
import '../router.dart';
import '../routes.dart';

/// Navy side navigation shared by every admin page (left of each admin
/// board). On a narrow window it sits above the page instead.
class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: LayoutBuilder(
        builder: (context, c) {
          final wide = c.maxWidth >= 240 + 560;
          final nav = _SideNav(location: location, wide: wide);
          if (wide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 240, child: nav),
                Expanded(child: child),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              nav,
              Expanded(child: child),
            ],
          );
        },
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.path);

  final String label;
  final String path;
}

const _items = [
  _NavItem('Risk queue', Routes.queue),
  _NavItem('Vetting', Routes.vetting),
  _NavItem('Inspections', Routes.inspections),
  _NavItem('Disputes', Routes.disputes),
  _NavItem('Vendors', Routes.vendors),
  _NavItem('Resources feed', Routes.resources),
  _NavItem('Rules and countries', Routes.rules),
];

class _SideNav extends ConsumerWidget {
  const _SideNav({required this.location, required this.wide});

  final String location;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = ref.watch(staffUserProvider);
    final waiting = ref.watch(queueCountProvider);
    final role = ref.watch(staffRoleProvider);
    final links = [
      for (final item in _items.where((i) => role != null && roleMayOpen(role, i.path)))
        _NavLink(
          label: item.label,
          selected: location == item.path,
          badge: item.path == Routes.queue ? waiting : null,
          onTap: () => context.go(item.path),
        ),
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Admin portal',
      child: Container(
        color: PoolrColors.navy,
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
              child: Row(
                children: [
                  const PoolrAppIcon(size: 32, radius: 8),
                  const SizedBox(width: 10),
                  Text(
                    'Poolr admin',
                    style: PoolrType.hero.copyWith(fontSize: 18, fontWeight: FontWeight.w800, color: PoolrColors.white),
                  ),
                ],
              ),
            ),
            const Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 14), child: _CountryPicker()),
            if (wide)
              for (final l in links) ...[l, const SizedBox(height: 4)]
            else
              Wrap(spacing: 4, runSpacing: 4, children: links),
            if (wide) const Spacer() else const SizedBox(height: 12),
            Padding(
              padding: EdgeInsets.fromLTRB(8, wide ? 16 : 0, 8, 0),
              child: Text(
                'Signed in as ${staff.name} · ${staff.role}',
                style: PoolrType.small.copyWith(color: PoolrColors.faint),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => ref.read(adminAuthRepositoryProvider).signOut(),
                style: TextButton.styleFrom(foregroundColor: PoolrColors.onNavyMuted, minimumSize: const Size(44, 44)),
                child: const Text('Sign out'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavLink extends StatelessWidget {
  const _NavLink({required this.label, required this.selected, required this.onTap, this.badge});

  final String label;
  final bool selected;
  final int? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      selected: selected,
      label: badge == null ? label : '$label, $badge waiting',
      excludeSemantics: true,
      child: Material(
        color: selected ? PoolrColors.ink : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          hoverColor: PoolrColors.ink,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: PoolrSpace.tap),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: PoolrType.bodySm.copyWith(
                      color: selected ? PoolrColors.white : PoolrColors.onNavyMuted,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: 10),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                      decoration: BoxDecoration(
                        color: PoolrColors.lightBlue,
                        borderRadius: BorderRadius.circular(PoolrRadius.pill),
                      ),
                      child: Text('$badge', style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.blue)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Country: All  UK US ▾": filters every page by country.
class _CountryPicker extends ConsumerWidget {
  const _CountryPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(countryFilterProvider);
    return PopupMenuButton<AdminCountry?>(
      tooltip: 'Choose a country',
      initialValue: selected,
      onSelected: ref.read(countryFilterProvider.notifier).select,
      itemBuilder: (_) => [
        const PopupMenuItem(value: null, child: Text('All')),
        for (final c in AdminCountry.values) PopupMenuItem(value: c, child: Text(c.code)),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(minHeight: PoolrSpace.tap),
        decoration: BoxDecoration(color: PoolrColors.ink, borderRadius: BorderRadius.circular(10)),
        child: Row(
          children: [
            Text.rich(
              TextSpan(
                text: 'Country: ',
                children: [
                  TextSpan(
                    text: selected?.code ?? 'All',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              style: PoolrType.caption.copyWith(color: PoolrColors.white),
            ),
            const Spacer(),
            Text(
              AdminCountry.values.map((c) => c.code).join(' '),
              style: PoolrType.caption.copyWith(color: PoolrColors.onNavyMuted),
            ),
            const SizedBox(width: 4),
            const Icon(LucideIcons.chevronDown, size: 14, color: PoolrColors.onNavyMuted),
          ],
        ),
      ),
    );
  }
}
