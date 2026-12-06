import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/dates.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'pool_providers.dart';
import 'share_sheet.dart';

enum _Way { share, notice, problem }

/// Board 9e. Leaving a rolling pool: bring someone to take the seat, give
/// notice (whoever leaves covers the empty seat), or report a problem.
class LeavePoolScreen extends ConsumerWidget {
  const LeavePoolScreen({super.key, required this.poolId});

  final String poolId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<(MyPool, LeaveQuote)>(
      value: ref.watch(leavePoolProvider(poolId)),
      builder: (v) => _LeaveBody(myPool: v.$1, quote: v.$2),
    );
  }
}

class _LeaveBody extends ConsumerStatefulWidget {
  const _LeaveBody({required this.myPool, required this.quote});

  final MyPool myPool;
  final LeaveQuote quote;

  @override
  ConsumerState<_LeaveBody> createState() => _LeaveBodyState();
}

class _LeaveBodyState extends ConsumerState<_LeaveBody> {
  _Way _way = _Way.share;
  bool _busy = false;

  Future<void> _act() async {
    final l10n = context.l10n;
    switch (_way) {
      case _Way.share:
        await showShareSheet(context, widget.myPool);
      case _Way.notice:
        setState(() => _busy = true);
        final messenger = ScaffoldMessenger.of(context);
        final router = GoRouter.of(context);
        await ref.read(poolsRepositoryProvider).giveNotice(widget.myPool.seatId);
        messenger.showSnackBar(SnackBar(content: Text(l10n.noticeGiven(PoolrDates.dayMonth(widget.quote.leavesAt)))));
        router.go(Routes.pool(widget.myPool.pool.id));
      case _Way.problem:
        // Report a problem (the Dispute Lab screens) arrives with the disputes PR.
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.notAvailableYet)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final p = widget.myPool;
    final q = widget.quote;
    final vendor = p.pool.deal.vendor.name;
    final price = money.format(p.priceNow);
    final last = money.format(q.lastMonth);

    final options = [
      (_Way.share, l10n.leaveShareTitle, l10n.leaveShareBody, l10n.leaveFree),
      (
        _Way.notice,
        l10n.leaveNoticeTitle(q.noticeDays),
        l10n.leaveNoticeBody(price, PoolrDates.dayMonth(q.leavesAt), vendor, money.format(q.normalPrice)),
        last,
      ),
      (_Way.problem, l10n.leaveProblemTitle(vendor), l10n.leaveProblemBody(vendor), l10n.leaveProblemPrice),
    ];
    final (cta, note) = switch (_way) {
      _Way.share => (l10n.leaveShareCta, l10n.leaveShareNote),
      _Way.notice => (l10n.leaveNoticeCta(last), l10n.leaveNoticeNote),
      _Way.problem => (l10n.leaveProblemCta, l10n.leaveProblemNote(vendor)),
    };

    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              titleStyle: PoolrType.strong.copyWith(fontSize: 14),
              title: l10n.leavePoolTitle(vendor),
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.pool(p.pool.id)),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                children: [
                  Semantics(header: true, child: Text(l10n.whyLeaving, style: PoolrType.title)),
                  const SizedBox(height: 6),
                  Text(l10n.whyLeavingRolling, style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.4)),
                  for (final (way, title, body, cost) in options)
                    _Option(
                      title: title,
                      body: body,
                      cost: cost,
                      selected: _way == way,
                      onTap: () => setState(() => _way = way),
                    ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      l10n.leaveFixedNote,
                      style: PoolrType.caption.copyWith(color: PoolrColors.ink, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            BottomActionBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PoolrButton(label: cta, onPressed: _busy ? null : _act),
                  const SizedBox(height: 8),
                  Text(note, textAlign: TextAlign.center, style: PoolrType.small),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.body,
    required this.cost,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String body;
  final String cost;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? PoolrColors.paleBlue : PoolrColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: selected ? PoolrColors.blue : PoolrColors.field, width: selected ? 1.5 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: PoolrColors.white,
                      border: Border.all(
                        color: selected ? PoolrColors.blue : PoolrColors.seatOpen,
                        width: selected ? 6 : 2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: '$title\n', style: PoolrType.strong.copyWith(fontSize: 15)),
                          TextSpan(
                            text: body,
                            style: const TextStyle(color: PoolrColors.ink),
                          ),
                        ],
                      ),
                      style: PoolrType.bodySm.copyWith(height: 1.45),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(cost, style: PoolrType.strong.copyWith(fontSize: 14)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
