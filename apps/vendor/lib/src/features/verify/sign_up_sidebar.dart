import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../routes.dart';

/// The navy sidebar board V0 draws beside the sign-up form, with Vetting
/// status selected. A copy of the portal shell's sidebar, because this page
/// sits outside the shell; the footer names the business signing up.
class SignUpSidebar extends StatelessWidget {
  const SignUpSidebar({super.key, required this.footer});

  /// "Clearcall Ltd · United Kingdom · GBP".
  final String footer;

  static const _items = [
    ('Dashboard', Routes.dashboard),
    ('Deals and pricing', Routes.deal),
    ('Pools and members', Routes.pools),
    ('Payouts', Routes.payouts),
    ('Inspections', Routes.inspections),
    ('Disputes', Routes.disputes),
    ('Vetting status', Routes.vetting),
    ('Settings', Routes.settings),
  ];

  @override
  Widget build(BuildContext context) {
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
            for (final (label, route) in _items) ...[
              _Link(label: label, route: route, selected: route == Routes.vetting),
              const SizedBox(height: 4),
            ],
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 0, 0),
              child: Text(
                footer,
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

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.route, required this.selected});

  final String label;
  final String route;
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
          onTap: () => context.go(route),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              label,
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
