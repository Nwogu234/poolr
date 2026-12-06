import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/admin_errors.dart';
import '../../providers.dart';
import '../../widgets/admin_ui.dart';
import 'queue_data.dart';

/// Which filter pill is on.
final _filterProvider = NotifierProvider.autoDispose<_FilterNotifier, QueueFilter>(_FilterNotifier.new);

class _FilterNotifier extends Notifier<QueueFilter> {
  @override
  QueueFilter build() => QueueFilter.all;

  void set(QueueFilter f) => state = f;
}

/// A1. Risk queue: everything waiting for staff, riskiest first.
class QueueScreen extends ConsumerWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(_filterProvider);
    final async = ref.watch(queueProvider(filter));
    final q = async.value;
    if (q == null) {
      return AdminPage(
        children: [
          const AdminPageHeader(
            kicker: 'Risk queue',
            title: 'Risk queue',
            subtitle: "Sorted by risk to members' money first, then by deadline. Claude sorts and summarises. A person decides.",
          ),
          const SizedBox(height: 20),
          if (async.hasError)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(adminErrorMessage(async.error!), style: AdminText.k),
                AdminLink('Try again', onPressed: () => ref.invalidate(queueProvider(filter))),
              ],
            )
          else
            Text('Loading the queue…', style: AdminText.k),
        ],
      );
    }
    final money = ref.watch(moneyFormatProvider);
    final country = ref.watch(countryFilterProvider);
    final now = ref.watch(clockProvider)();
    final setFilter = ref.read(_filterProvider.notifier).set;
    final rows = q.items;
    String pill(String name, QueueFilter f) => q.counts[f] == null ? name : '$name ${q.counts[f]}';

    return AdminPage(
      children: [
        AdminPageHeader(
          kicker: 'Risk queue',
          title: '${q.waiting ?? rows.length} things waiting',
          subtitle: "Sorted by risk to members' money first, then by deadline. Claude sorts and summarises. A person decides.",
        ),
        const SizedBox(height: 20),
        AutoGrid(
          children: [
            FigureCard(label: 'Overdue', value: '${q.overdue}', color: PoolrColors.red),
            FigureCard(
              label: 'Payments on hold',
              value: money.format(Money(q.paymentsOnHoldMinor, country?.currency ?? 'GBP')),
            ),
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
                  for (final (f, name) in [
                    (QueueFilter.all, 'All'),
                    (QueueFilter.disputes, 'Disputes'),
                    (QueueFilter.vetting, 'Vetting'),
                    (QueueFilter.inspections, 'Inspections'),
                    (QueueFilter.mine, 'Assigned to me'),
                  ])
                    FilterPill(label: pill(name, f), selected: filter == f, onTap: () => setFilter(f)),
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
                        i.dueLabel(now),
                        style: i.overdueAt(now)
                            ? const TextStyle(color: PoolrColors.red, fontWeight: FontWeight.w700)
                            : null,
                      ),
                      AdminLink('Open', semanticLabel: 'Open ${i.title}', onPressed: () => context.go(i.openLocation)),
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
