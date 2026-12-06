import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';

final inboxProvider = StreamProvider.autoDispose<List<InboxItem>>(
  (ref) => ref.watch(inboxRepositoryProvider).watchItems(),
);

/// Board 2b. Messages grouped into Needs you, Today and This week.
class InboxScreen extends ConsumerWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final items = ref.watch(inboxProvider);
    final now = ref.watch(clockProvider)();
    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  PoolrIconButton(
                    icon: LucideIcons.chevronLeft,
                    tooltip: l10n.back,
                    onPressed: () => context.canPop() ? context.pop() : context.go(Routes.deals),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(header: true, child: Text(l10n.inboxTitle, style: PoolrType.screenTitle)),
                  ),
                  // Notification settings (17c) arrive with the account screens.
                  PoolrLink(label: l10n.inboxSettings, onPressed: () => _notYet(context)),
                ],
              ),
            ),
            ...items.when(
              loading: () => [
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (_, _) => [
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(l10n.somethingWentWrong, style: PoolrType.bodySm),
                ),
              ],
              data: (list) => list.isEmpty
                  ? [
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(l10n.inboxEmpty, style: PoolrType.bodySm),
                      ),
                    ]
                  : _grouped(context, list, now),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _grouped(BuildContext context, List<InboxItem> list, DateTime now) {
    final l10n = context.l10n;
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(const Duration(days: 6));
    final groups = <String, List<InboxItem>>{
      l10n.inboxNeedsYou: [
        for (final i in list)
          if (i.needsAction) i,
      ],
      l10n.inboxToday: [
        for (final i in list)
          if (!i.needsAction && !i.at.isBefore(today)) i,
      ],
      l10n.inboxThisWeek: [
        for (final i in list)
          if (!i.needsAction && i.at.isBefore(today) && !i.at.isBefore(weekStart)) i,
      ],
      l10n.inboxEarlier: [
        for (final i in list)
          if (!i.needsAction && i.at.isBefore(weekStart)) i,
      ],
    };
    return [
      for (final MapEntry(key: label, value: entries) in groups.entries)
        if (entries.isNotEmpty) ...[
          _Label(label),
          for (final (n, item) in entries.indexed)
            _Message(item: item, showTime: label == l10n.inboxToday, now: now, last: n == entries.length - 1),
        ],
    ];
  }
}

void _notYet(BuildContext context) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.notAvailableYet)));

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: Semantics(
        header: true,
        child: Text(
          text.toUpperCase(),
          style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.slate, letterSpacing: 0.6),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.item, required this.showTime, required this.now, required this.last});

  final InboxItem item;
  final bool showTime;
  final DateTime now;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (icon, tint, fg) = switch (item.kind) {
      InboxKind.cardExpiring => (LucideIcons.creditCard, PoolrColors.amberTint, PoolrColors.amber),
      InboxKind.memberJoined => (LucideIcons.userPlus, PoolrColors.lightBlue, PoolrColors.blue),
      InboxKind.comment => (LucideIcons.messageCircle, PoolrColors.mist, PoolrColors.ink),
      InboxKind.priceDrop => (LucideIcons.arrowDown, PoolrColors.greenTint, PoolrColors.green),
      InboxKind.report => (LucideIcons.shield, PoolrColors.goodTint, PoolrColors.blue),
      InboxKind.disputeUpdate => (LucideIcons.circleAlert, PoolrColors.amberTint, PoolrColors.amber),
      InboxKind.paymentReminder => (LucideIcons.clock, PoolrColors.mist, PoolrColors.ink),
    };
    final detail = showTime ? '${item.detail} · ${l10n.hoursAgo(now.difference(item.at).inHours)}' : item.detail;
    // Only the inspection report is built so far; the other targets arrive in later updates.
    final VoidCallback onTap = item.kind == InboxKind.report && item.subjectId != null
        ? () => context.push(Routes.report(item.subjectId!))
        : () => _notYet(context);
    return Material(
      color: item.needsAction ? PoolrColors.amberSoft : PoolrColors.white,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            border: Border(
              top: const BorderSide(color: PoolrColors.divider),
              bottom: last ? const BorderSide(color: PoolrColors.divider) : BorderSide.none,
            ),
          ),
          child: MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(12)),
                  child: Icon(icon, size: 20, color: fg),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, style: PoolrType.strong.copyWith(fontSize: 14, height: 1.4)),
                      const SizedBox(height: 2),
                      Text(detail, style: PoolrType.small),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
