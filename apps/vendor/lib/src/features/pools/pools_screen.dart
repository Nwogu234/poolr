import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/portal_widgets.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'pools_data.dart';

/// Board V4. Pools and members: the vendor's pools for one product, with
/// one pool open on the right (members, questions, reply).
class PoolsScreen extends ConsumerWidget {
  const PoolsScreen({super.key, this.poolId});

  /// The pool open on the right (Pool 7 on the board when null).
  final String? poolId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(poolsDataProvider);
    final view = ref.watch(poolsControllerProvider);
    final open = data.pool(poolId ?? data.defaultPoolId) ?? data.pool(data.defaultPoolId)!;
    final product = data.products.firstWhere((p) => p.id == (view.productId ?? open.productId));

    return PortalPage(
      children: [
        Text('Pools and members', style: PortalType.kicker),
        const SizedBox(height: 2),
        _ProductTabs(data: data, selected: product),
        const SizedBox(height: 10),
        Semantics(
          header: true,
          child: Text(
            '${product.name}: ${_count(data.pools.where((p) => p.productId == product.id).length, 'pool')}, '
            '${product.businessCount} businesses',
            style: PortalType.pageTitle,
          ),
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Text(
              'One product, many pools. Each pool holds up to 5 businesses. When a pool is full, the next business '
              'to join starts a new one automatically, so a product can have as many pools as it has demand.',
              style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, c) {
            final list = _PoolList(data: data, product: product, open: open);
            final detail = _PoolDetail(key: ValueKey(open.id), pool: open);
            // CSS flex 3 1 520px / 2 1 340px (content box, so plus 42 for
            // padding and border) with a 20 gap, as on the board.
            const gap = 20.0;
            const a = 562.0, b = 382.0;
            if (c.maxWidth < a + b + gap) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  list,
                  const SizedBox(height: gap),
                  detail,
                ],
              );
            }
            final spare = c.maxWidth - a - b - gap;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: a + spare * 3 / 5, child: list),
                const SizedBox(width: gap),
                SizedBox(width: b + spare * 2 / 5, child: detail),
              ],
            );
          },
        ),
      ],
    );
  }
}

String _count(int n, String noun) => '$n ${n == 1 ? noun : '${noun}s'}';

/// A tappable label that draws small but takes a 44 high tap area, centred
/// on what it draws (the surrounding spacing is reduced to match).
class _Tap extends StatelessWidget {
  const _Tap({required this.onTap, required this.child, this.selected = false});

  final VoidCallback? onTap;
  final Widget child;
  final bool selected;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: PoolrSpace.tap,
        child: Center(widthFactor: 1, child: child),
      ),
    ),
  );
}

class _ProductTabs extends ConsumerWidget {
  const _ProductTabs({required this.data, required this.selected});

  final PoolsData data;
  final VendorProduct selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = PoolrType.bodySm;
    return Wrap(
      spacing: 8,
      children: [
        for (final p in data.products)
          _Tap(
            selected: p.id == selected.id,
            onTap: () => ref.read(poolsControllerProvider.notifier).selectProduct(p.id),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: p.id == selected.id ? PoolrColors.navy : null,
                borderRadius: BorderRadius.circular(10),
                border: p.id == selected.id
                    ? Border.all(color: PoolrColors.navy)
                    : Border.all(color: PoolrColors.field),
              ),
              child: Text(
                '${p.name} · ${_count(data.pools.where((x) => x.productId == p.id).length, 'pool')}',
                style: p.id == selected.id
                    ? style.copyWith(color: PoolrColors.white, fontWeight: FontWeight.w700)
                    : style,
              ),
            ),
          ),
        // No designed screen yet: a button that does nothing for now.
        _Tap(
          onTap: () {},
          child: CustomPaint(
            painter: const _DashedBorder(color: Color(0xFFC7D0E2), radius: 10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                '+ Add a product',
                style: style.copyWith(fontWeight: FontWeight.w700, color: PoolrColors.blue),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The 1px dashed outline of "+ Add a product".
class _DashedBorder extends CustomPainter {
  const _DashedBorder({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final rect = RRect.fromRectAndRadius((Offset.zero & size).deflate(0.5), Radius.circular(radius));
    for (final metric in (Path()..addRRect(rect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 6) {
        canvas.drawPath(metric.extractPath(d, d + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color || old.radius != radius;
}

bool _matches(VendorPool p, PoolFilter f, PoolStatusKind status) => switch (f) {
  PoolFilter.all => true,
  PoolFilter.needReply => status == PoolStatusKind.questionWaiting,
  PoolFilter.forming => status == PoolStatusKind.forming,
  PoolFilter.renewingSoon => status == PoolStatusKind.renewing,
};

/// The pool's status now: a question the vendor has replied to no longer waits.
PoolStatusKind _statusOf(VendorPool p, PoolsViewState view) =>
    p.status == PoolStatusKind.questionWaiting && (view.posted[p.id]?.isNotEmpty ?? false)
    ? PoolStatusKind.allGood
    : p.status;

/// Rows shown before "Show all".
const _firstRows = 6;

class _PoolList extends ConsumerWidget {
  const _PoolList({required this.data, required this.product, required this.open});

  final PoolsData data;
  final VendorProduct product;
  final VendorPool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(poolsControllerProvider);
    final controller = ref.read(poolsControllerProvider.notifier);
    final pools = data.pools.where((p) => p.productId == product.id).toList();
    int countOf(PoolFilter f) => pools.where((p) => _matches(p, f, _statusOf(p, view))).length;
    final matched = pools.where((p) => _matches(p, view.filter, _statusOf(p, view))).toList();
    final shown = view.showAll ? matched : matched.take(_firstRows).toList();

    return PortalCard(
      padding: const EdgeInsets.fromLTRB(20, 13, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (f, label) in [
                (PoolFilter.all, 'All'),
                (PoolFilter.needReply, 'Need a reply'),
                (PoolFilter.forming, 'Forming'),
                (PoolFilter.renewingSoon, 'Renewing soon'),
              ])
                _Tap(
                  selected: view.filter == f,
                  onTap: () => controller.selectFilter(f),
                  child: _Chip(label: '$label ${countOf(f)}', on: view.filter == f),
                ),
            ],
          ),
          const SizedBox(height: 5),
          _PoolTable(pools: shown, openId: open.id, view: view),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: 'Seat changes:', style: PoolrType.strong),
                  TextSpan(
                    text:
                        ' when a member leaves, their seat is offered first to businesses waiting for this product, '
                        "and pools merge if everyone's price goes down. The leaver pays their last month at your "
                        "normal price, which you receive.${product.seatNote == null ? '' : ' ${product.seatNote}'}",
                  ),
                ],
              ),
              style: PoolrType.bodySm.copyWith(height: 1.5),
            ),
          ),
          Row(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text('Showing ${shown.length} of ${matched.length}', style: PortalType.kicker),
              ),
              if (shown.length < matched.length) ...[
                Text(' · ', style: PortalType.kicker),
                Semantics(
                  link: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: controller.showAll,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'Show all',
                        style: PortalType.kicker.copyWith(fontWeight: FontWeight.w700, color: PoolrColors.blue),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.on});

  final String label;
  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: on ? PoolrColors.navy : null,
      borderRadius: BorderRadius.circular(PoolrRadius.pill),
      border: Border.all(color: on ? PoolrColors.navy : PoolrColors.field),
    ),
    child: Text(
      label,
      style: on
          ? PoolrType.caption.copyWith(color: PoolrColors.white, fontWeight: FontWeight.w700)
          : PoolrType.caption.copyWith(color: PoolrColors.navy),
    ),
  );
}

/// Column widths of the board's table (the Pool column takes the rest).
const _colMembers = 81.0;
const _colPrice = 83.0;
const _colStarted = 90.0;
const _colStatus = 166.0;
const _tableMin = 600.0;

class _PoolTable extends StatelessWidget {
  const _PoolTable({required this.pools, required this.openId, required this.view});

  final List<VendorPool> pools;
  final String openId;
  final PoolsViewState view;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final width = c.maxWidth < _tableMin ? _tableMin : c.maxWidth;
        final table = SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: PoolrColors.line)),
                ),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    for (final (label, w) in [
                      ('Pool', null),
                      ('Members', _colMembers),
                      ('Price now', _colPrice),
                      ('Started', _colStarted),
                      ('Status', _colStatus),
                    ])
                      _cell(Text(label, style: PortalType.th), w),
                  ],
                ),
              ),
              for (final p in pools) _row(context, p),
            ],
          ),
        );
        if (width == c.maxWidth) return table;
        return SingleChildScrollView(scrollDirection: Axis.horizontal, child: table);
      },
    );
  }

  Widget _cell(Widget child, double? width) {
    final padded = Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: child);
    return width == null ? Expanded(child: padded) : SizedBox(width: width, child: padded);
  }

  Widget _row(BuildContext context, VendorPool p) {
    final open = p.id == openId;
    final text = PoolrType.bodySm;
    return Semantics(
      button: true,
      selected: open,
      label: 'Open ${p.title}',
      child: Material(
        color: open ? PoolrColors.mist : PoolrColors.white,
        child: InkWell(
          onTap: () => context.go(Routes.pool(p.id)),
          child: Container(
            constraints: const BoxConstraints(minHeight: PoolrSpace.tap),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: PoolrColors.divider)),
            ),
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                _cell(
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: 'Pool ${p.number}', style: open ? PoolrType.strong : null),
                        TextSpan(text: ' · ${p.name}'),
                      ],
                    ),
                    style: text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  null,
                ),
                _cell(Text('${p.seatsNow} of ${p.seatsMax}', style: text), _colMembers),
                _cell(
                  Text(
                    p.currentPriceMinor == null ? '–' : money(p.currentPriceMinor!, currency: p.currency),
                    style: text,
                  ),
                  _colPrice,
                ),
                _cell(Text(p.started, style: text), _colStarted),
                _cell(Align(alignment: Alignment.centerLeft, child: _StatusLabel(p, _statusOf(p, view))), _colStatus),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel(this.pool, this.status);

  final VendorPool pool;
  final PoolStatusKind status;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (status) {
      PoolStatusKind.questionWaiting => ('Question waiting', PoolrColors.amberTint, PoolrColors.amber),
      PoolStatusKind.renewing => ('Renewing in ${pool.renewsInDays} days', PoolrColors.goodTint, PoolrColors.blue),
      PoolStatusKind.forming => ('${pool.seatsToStart} more to start', PoolrColors.divider, PoolrColors.slate),
      PoolStatusKind.allGood => ('All good', PoolrColors.greenTint, PoolrColors.green),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
      child: Text(label, style: PoolrType.strong.copyWith(fontSize: 12, color: fg)),
    );
  }
}

/// The open pool: members, the price note, questions and the reply box.
class _PoolDetail extends ConsumerStatefulWidget {
  const _PoolDetail({super.key, required this.pool});

  final VendorPool pool;

  @override
  ConsumerState<_PoolDetail> createState() => _PoolDetailState();
}

class _PoolDetailState extends ConsumerState<_PoolDetail> {
  late final TextEditingController _reply;
  bool _blocked = false;

  VendorPool get pool => widget.pool;

  @override
  void initState() {
    super.initState();
    _reply = TextEditingController(text: ref.read(poolsControllerProvider).drafts[pool.id] ?? pool.draftReply);
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  void _send() {
    final text = _reply.text.trim();
    if (text.isEmpty) return;
    if (hasPaymentDetails(text)) {
      setState(() => _blocked = true);
      return;
    }
    final controller = ref.read(poolsControllerProvider.notifier);
    final mine = ref.read(poolsControllerProvider).posted[pool.id] ?? const [];
    controller.reply(
      pool.id,
      PoolComment(
        id: '${pool.id}-reply-${mine.length + 1}',
        authorName: ref.read(vendorIdentityProvider).shortName,
        body: text,
        age: 'just now',
        asVendor: true,
      ),
    );
    _reply.clear();
  }

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(poolsControllerProvider);
    final thread = [
      for (final c in [...pool.comments, ...?view.posted[pool.id]])
        c.copyWith(pinned: c.pinned || view.pinned.contains(c.id)),
    ];
    // Pinned comments first, otherwise oldest first.
    final ordered = [...thread.where((c) => c.pinned), ...thread.where((c) => !c.pinned)];
    final price = pool.currentPriceMinor == null
        ? 'Forming'
        : '${money(pool.currentPriceMinor!, currency: pool.currency)} each';

    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${pool.title} · ${pool.seatsNow} of ${pool.seatsMax} · $price', style: PortalType.kicker),
          const SizedBox(height: 4),
          Semantics(header: true, child: Text('Members', style: PortalType.cardTitle)),
          const SizedBox(height: 8),
          for (final m in pool.members)
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: m.businessName),
                  TextSpan(text: ' · ${m.note}', style: PortalType.kicker),
                ],
              ),
              style: PoolrType.bodySm.copyWith(height: 1.9),
            ),
          if (pool.priceDropNote != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: PoolrColors.goodTint, borderRadius: BorderRadius.circular(10)),
              child: Text(pool.priceDropNote!, style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.blue)),
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            // No designed screen yet: a button that does nothing for now.
            child: Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: Text(
                  'Ask to remove a member',
                  style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.blue),
                ),
              ),
            ),
          ),
          Text(
            'Needs a reason and goes to Poolr. Without a good reason, you carry the cost of the empty seat and the '
            'others keep their price.',
            style: PoolrType.small.copyWith(height: 1.45),
          ),
          const SizedBox(height: 18),
          Semantics(header: true, child: Text('Questions', style: PortalType.cardTitle)),
          if (ordered.isEmpty) ...[const SizedBox(height: 8), Text('No questions yet.', style: PortalType.kicker)],
          for (final c in ordered) ...[
            const SizedBox(height: 8),
            _CommentBox(
              comment: c,
              onPin: c.asVendor ? () => ref.read(poolsControllerProvider.notifier).togglePin(c.id) : null,
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: 90,
            child: TextField(
              controller: _reply,
              maxLines: null,
              expands: true,
              textAlignVertical: TextAlignVertical.top,
              style: PoolrType.bodySm.copyWith(height: 1.3),
              onChanged: (t) {
                ref.read(poolsControllerProvider.notifier).saveDraft(pool.id, t);
                if (_blocked) setState(() => _blocked = false);
              },
              decoration: InputDecoration(
                isCollapsed: true,
                contentPadding: const EdgeInsets.all(12),
                filled: true,
                fillColor: PoolrColors.white,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _blocked ? PoolrColors.red : PoolrColors.field),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: _blocked ? PoolrColors.red : PoolrColors.blue, width: 1.5),
                ),
              ),
            ),
          ),
          if (_blocked) ...[
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(
                "For your safety, comments can't include card or bank details.",
                style: PoolrType.caption.copyWith(color: PoolrColors.red, fontWeight: FontWeight.w700),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text('Replying within 4 hours counts towards your Stamp of Trust.', style: PortalType.kicker),
          const SizedBox(height: 10),
          Semantics(
            button: true,
            child: Material(
              color: PoolrColors.blue,
              borderRadius: BorderRadius.circular(10),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _send,
                highlightColor: PoolrColors.deepBlue,
                splashColor: PoolrColors.deepBlue,
                child: SizedBox(
                  height: PoolrSpace.tap,
                  child: Center(
                    child: Text(
                      'Reply to the pool',
                      style: PoolrType.strong.copyWith(fontSize: 15, color: PoolrColors.white),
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

/// A question or reply in the thread. Only the vendor's own replies can be
/// pinned ([onPin] is null for members' comments and Poolr notices).
class _CommentBox extends StatelessWidget {
  const _CommentBox({required this.comment, this.onPin});

  final PoolComment comment;
  final VoidCallback? onPin;

  @override
  Widget build(BuildContext context) {
    final header = Text.rich(
      TextSpan(
        children: [
          TextSpan(text: comment.authorName, style: PoolrType.strong),
          TextSpan(text: ' · ${comment.age}', style: PortalType.kicker),
        ],
      ),
      style: PoolrType.bodySm.copyWith(height: 1.5),
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onPin == null)
            header
          else
            Row(
              children: [
                Expanded(child: header),
                Semantics(
                  button: true,
                  label: comment.pinned ? 'Unpin your reply' : 'Pin your reply',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onPin,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text(
                        comment.pinned ? 'Unpin' : 'Pin',
                        style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.blue),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          // Plain text: never markup or links.
          Text(comment.body, style: PoolrType.bodySm.copyWith(height: 1.5)),
        ],
      ),
    );
  }
}
