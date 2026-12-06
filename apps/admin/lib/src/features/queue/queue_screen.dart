import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../providers.dart';
import '../../widgets/admin_ui.dart';
import 'queue_data.dart';

/// Which filter pill is on. null kind + !mine = All.
typedef _Filter = ({QueueKind? kind, bool mine});

final _filterProvider = NotifierProvider.autoDispose<_FilterNotifier, _Filter>(_FilterNotifier.new);

class _FilterNotifier extends Notifier<_Filter> {
  @override
  _Filter build() => (kind: null, mine: false);

  void set(_Filter f) => state = f;
}

/// A1. Risk queue: everything waiting for staff, riskiest first.
class QueueScreen extends ConsumerWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(queueProvider);
    final money = ref.watch(moneyFormatProvider);
    final country = ref.watch(countryFilterProvider);
    final filter = ref.watch(_filterProvider);
    final setFilter = ref.read(_filterProvider.notifier).set;

    final rows = q.items.where((i) {
      if (country != null && i.country != country.code) return false;
      if (filter.mine) return i.assignedToMe;
      return filter.kind == null || i.kind == filter.kind;
    }).toList();

    return AdminPage(
      children: [
        AdminPageHeader(
          kicker: 'Risk queue',
          title: '${q.waiting} things waiting',
          subtitle: "Sorted by risk to members' money first, then by deadline. Claude sorts and summarises. A person decides.",
        ),
        const SizedBox(height: 20),
        AutoGrid(
          children: [
            FigureCard(label: 'Overdue', value: '${q.overdue}', color: PoolrColors.red),
            FigureCard(label: 'Payments on hold', value: money.format(Money(q.heldMinor, q.currency))),
            FigureCard(label: 'Open disputes', value: '${q.openDisputes}'),
            FigureCard(label: 'Inspections due this month', value: '${q.inspectionsDueThisMonth}'),
          ],
        ),
        const SizedBox(height: 20),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterPill(
                    label: 'All ${q.waiting}',
                    selected: filter.kind == null && !filter.mine,
                    onTap: () => setFilter((kind: null, mine: false)),
                  ),
                  for (final (k, name) in [
                    (QueueKind.dispute, 'Disputes'),
                    (QueueKind.vetting, 'Vetting'),
                    (QueueKind.inspection, 'Inspections'),
                  ])
                    FilterPill(
                      label: '$name ${q.counts[k] ?? 0}',
                      selected: filter.kind == k,
                      onTap: () => setFilter((kind: k, mine: false)),
                    ),
                  FilterPill(
                    label: 'Assigned to me ${q.assignedToMe}',
                    selected: filter.mine,
                    onTap: () => setFilter((kind: null, mine: true)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AdminTable(
                columns: const ['Risk', 'What', 'Type', 'Country', "Why it's here", 'Due', ''],
                rows: [
                  for (final i in rows)
                    [
                      _RiskPill(i.risk),
                      Text(i.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(i.kind.label),
                      Text(i.country),
                      Text(i.why),
                      Text(
                        i.due,
                        style: i.overdue ? const TextStyle(color: PoolrColors.red, fontWeight: FontWeight.w700) : null,
                      ),
                      AdminLink('Open', semanticLabel: 'Open ${i.title}', onPressed: () => context.go(i.kind.route)),
                    ],
                ],
              ),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Nothing waiting here.', style: AdminText.k),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RiskPill extends StatelessWidget {
  const _RiskPill(this.risk);

  final Risk risk;

  @override
  Widget build(BuildContext context) => switch (risk) {
    Risk.high => const AdminPill('High', tone: PillTone.red),
    Risk.medium => const AdminPill('Medium', tone: PillTone.amber),
    Risk.low => const AdminPill('Low', tone: PillTone.blue),
  };
}
