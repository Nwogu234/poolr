import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'deal_card.dart';

class _Category extends Notifier<int> {
  @override
  int build() => 0;

  void select(int i) => state = i;
}

final _categoryProvider = NotifierProvider.autoDispose<_Category, int>(_Category.new);

final _categoriesProvider = FutureProvider.autoDispose<List<String>>(
  (ref) => ref.watch(dealsRepositoryProvider).categories(),
);

final _fillingNowProvider = FutureProvider.autoDispose<List<DealListing>>((ref) async {
  final cats = await ref.watch(_categoriesProvider.future);
  final i = ref.watch(_categoryProvider);
  return ref.watch(dealsRepositoryProvider).fillingNow(category: i == 0 ? null : cats[i]);
});

/// Board 2. Poolr Deals, the home tab.
class DealsScreen extends ConsumerWidget {
  const DealsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final user = ref.watch(currentUserProvider).value;
    final hour = ref.watch(clockProvider)().hour;
    final first = user?.firstName ?? '';
    final greeting = hour < 12
        ? l10n.greetingMorning(first)
        : hour < 18
        ? l10n.greetingAfternoon(first)
        : l10n.greetingEvening(first);
    final cats = ref.watch(_categoriesProvider).value ?? const <String>[];
    final deals = ref.watch(_fillingNowProvider);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(_fillingNowProvider.future),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const TabHeader(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(user?.businessName ?? '', style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
                const SizedBox(height: 2),
                Semantics(header: true, child: Text(greeting, style: PoolrType.title)),
                const SizedBox(height: 14),
                PoolrSearchField(
                  hint: l10n.searchHint,
                  // Search and voice open Start a pool, which arrives with My Pools.
                  onVoice: () {},
                ),
              ],
            ),
          ),
          if (cats.isNotEmpty)
            ChipRow(
              labels: cats,
              selected: ref.watch(_categoryProvider),
              onSelected: (i) => ref.read(_categoryProvider.notifier).select(i),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Semantics(header: true, child: Text(l10n.poolsFillingNow, style: PoolrType.section)),
                ),
                PoolrLink(label: l10n.seeAll, onPressed: () {}),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ...deals.when(
            loading: () => [
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (_, _) => [Padding(padding: const EdgeInsets.all(20), child: Text(l10n.somethingWentWrong))],
            data: (list) => list.isEmpty
                ? [
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(l10n.noDealsYet, style: PoolrType.caption),
                    ),
                  ]
                : [
                    for (final l in list)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        // The deal page arrives in the next update.
                        child: DealCard(listing: l, onTap: () => context.push(Routes.deal(l.deal.id))),
                      ),
                  ],
          ),
        ],
      ),
    );
  }
}

/// Logo, Inbox bell and Account avatar: the header of every tab.
class TabHeader extends ConsumerWidget {
  const TabHeader({super.key, this.title});

  /// Tabs other than Deals show their title instead of the logo.
  final String? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final user = ref.watch(currentUserProvider).value;
    final initials = (user?.fullName ?? '')
        .split(' ')
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Row(
        children: [
          if (title == null)
            const PoolrWordmark()
          else
            Semantics(header: true, child: Text(title!, style: PoolrType.screenTitle)),
          const Spacer(),
          // Account (12) arrives in a later update.
          PoolrIconButton(
            icon: LucideIcons.bell,
            tooltip: l10n.inboxTooltip,
            badge: true,
            onPressed: () => context.push(Routes.inbox),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: l10n.accountTooltip,
            child: Semantics(
              button: true,
              label: l10n.accountTooltip,
              excludeSemantics: true,
              child: Material(
                color: PoolrColors.lightBlue,
                borderRadius: BorderRadius.circular(PoolrRadius.md),
                child: InkWell(
                  borderRadius: BorderRadius.circular(PoolrRadius.md),
                  onTap: () => context.go('/'),
                  child: SizedBox.square(
                    dimension: 44,
                    child: Center(
                      child: Text(initials, style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.blue)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
