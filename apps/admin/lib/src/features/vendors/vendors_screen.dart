import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/admin_errors.dart';
import '../../routes.dart';
import '../../widgets/admin_ui.dart';
import 'vendors_data.dart';

/// A5. Vendors and categories: who is listed, how many slots each category
/// has, and where members want vendors Poolr does not have yet.
class VendorsScreen extends ConsumerWidget {
  const VendorsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(vendorsOverviewProvider);

    return AdminPage(
      children: [
        const AdminPageHeader(
          kicker: 'Vendors',
          title: 'Vendors and categories',
          subtitle: 'Few vendors per category, chosen on quality. Demand tells you where to recruit next.',
        ),
        const SizedBox(height: 20),
        overview.when(
          skipLoadingOnReload: true,
          data: (data) => _VendorsBody(data: data),
          loading: () => Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('Loading vendors…', style: AdminText.k),
          ),
          error: (e, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(adminErrorMessage(e), style: AdminText.body),
              AdminLink('Try again', onPressed: () => ref.invalidate(vendorsOverviewProvider)),
            ],
          ),
        ),
      ],
    );
  }
}

/// The loaded page. Every list comes from the server already narrowed to
/// the side menu's country.
class _VendorsBody extends StatelessWidget {
  const _VendorsBody({required this.data});

  final VendorsOverview data;

  @override
  Widget build(BuildContext context) {
    final vendors = data.vendors;
    return _VendorsColumns(
      left: AdminCard(
        title: 'Listed vendors',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminTable(
              columns: const ['Vendor', 'Category', 'Country', 'Grade', 'Score', 'Strikes', 'Fee'],
              rows: [
                for (final v in vendors)
                  [
                    Text(v.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(v.category),
                    CountryCode(v.countries),
                    v.grade == StampGrade.vetted ? const _VettedPill() : AdminGradePill(v.grade),
                    Text(v.score?.toString() ?? '–'),
                    Text('${v.strikes}'),
                    Text(v.feeLabel),
                  ],
              ],
            ),
            if (vendors.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('No vendors listed here yet.', style: AdminText.k),
              ),
          ],
        ),
      ),
      right: [
        _SideCard(
          title: 'Category slots · ${data.slotsCountry}',
          children: [
            const SizedBox(height: 8),
            AdminTable(
              columns: const ['Category', 'Slots', 'Waitlist'],
              rows: [
                for (final s in data.slots)
                  [Text(s.category), Text('${s.slotsUsed} of ${s.maxVendors}'), Text('${s.waitlist}')],
              ],
            ),
            if (data.slots.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('No categories set up here yet.', style: AdminText.k),
              ),
            AdminLink('Change slots', onPressed: () => context.go(Routes.rules)),
          ],
        ),
        _SideCard(
          title: 'Demand with no vendor',
          color: PoolrColors.lightBlue,
          borderColor: PoolrColors.onBlueMuted,
          children: [
            const SizedBox(height: 8),
            Text(data.gaps.map((g) => g.label).join('\n'), style: AdminText.body.copyWith(height: 1.9)),
            AdminLink(
              'Invite vendors to apply',
              onPressed: () => ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(content: Text('Invites to apply go out once vendor sign-up is connected')),
                ),
            ),
          ],
        ),
        _SideCard(
          title: 'Connect pools: vendors members want',
          children: [
            const SizedBox(height: 4),
            Text('Pro members arranging deals outside Poolr. Each is a recruiting lead.', style: AdminText.k),
            const SizedBox(height: 8),
            // Vendor names and websites are typed by members: plain text,
            // and the website is never shown as a link.
            AdminTable(
              columns: const ['Vendor', 'Pools', 'Businesses', 'Invites'],
              rows: [
                for (final c in data.connect)
                  [Text(c.vendor), Text('${c.pools}'), Text('${c.businesses}'), Text('${c.invites}')],
              ],
            ),
            if (data.connect.isNotEmpty)
              AdminLink('Invite ${data.connect.first.vendor} to apply', onPressed: () => context.go(Routes.vetting)),
          ],
        ),
      ],
    );
  }
}

/// The A5 body: `flex: 3 1 560px` and `flex: 2 1 340px` with a 20 gap, as
/// on the board, wrapping to one column when both do not fit. The left
/// basis is the card's content box, so its 20 padding and 1 border count on
/// top (602 in all). The shared [TwoColumns] splits 3:2 without the bases,
/// so its columns differ.
class _VendorsColumns extends StatelessWidget {
  const _VendorsColumns({required this.left, required this.right});

  final Widget left;
  final List<Widget> right;

  static const _gap = 20.0;
  static const _leftBasis = 602.0;
  static const _rightBasis = 340.0;

  @override
  Widget build(BuildContext context) {
    final rightColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < right.length; i++) ...[if (i > 0) const SizedBox(height: 16), right[i]],
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        final free = c.maxWidth - _leftBasis - _rightBasis - _gap;
        if (free < 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              const SizedBox(height: _gap),
              rightColumn,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: _leftBasis + free * 3 / 5, child: left),
            const SizedBox(width: _gap),
            SizedBox(width: _rightBasis + free * 2 / 5, child: rightColumn),
          ],
        );
      },
    );
  }
}

/// A card in the right column. The link at the foot is 44 high for tapping
/// while the board draws it 18 high, so the bottom padding is trimmed to
/// keep the text where the board has it.
class _SideCard extends StatelessWidget {
  const _SideCard({
    required this.title,
    required this.children,
    this.color = PoolrColors.white,
    this.borderColor = PoolrColors.line,
  });

  final String title;
  final List<Widget> children;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 7),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(header: true, child: Text(title, style: AdminText.h2)),
          ...children,
        ],
      ),
    );
  }
}

/// "Vetted" as board A5 draws it: blue outline, blue text, no fill. The
/// shared [AdminGradePill] fills Vetted grey.
class _VettedPill extends StatelessWidget {
  const _VettedPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: PoolrColors.blue, width: 1.5),
        borderRadius: BorderRadius.circular(PoolrRadius.pill),
      ),
      child: Text(
        StampGrade.vetted.label,
        style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.blue),
        softWrap: false,
      ),
    );
  }
}
