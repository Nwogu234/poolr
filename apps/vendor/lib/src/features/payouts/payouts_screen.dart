import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/portal_widgets.dart';
import '../../data/backend.dart';
import '../../routes.dart';
import 'bank_check.dart';
import 'payouts_data.dart';
import 'payouts_repository.dart';

/// Board V5. Payouts: when the vendor gets paid, what is held and why.
class PayoutsScreen extends ConsumerStatefulWidget {
  const PayoutsScreen({super.key});

  @override
  ConsumerState<PayoutsScreen> createState() => _PayoutsScreenState();
}

class _PayoutsScreenState extends ConsumerState<PayoutsScreen> {
  /// "Mark setup done" recorded with `confirm_setup`: the held money is
  /// shown as released.
  bool _setupDone = false;
  bool _sending = false;

  /// Why `confirm_setup` was refused, shown under the buttons.
  String? _setupError;

  Future<void> _markSetupDone(DeliveryHold hold) async {
    setState(() {
      _sending = true;
      _setupError = null;
    });
    try {
      await PayoutsRepository(ref.read(poolrApiProvider)).confirmSetup(hold.seatId);
      if (!mounted) return;
      setState(() => _setupDone = true);
      ref.invalidate(payoutsProvider);
    } on PoolrRpcException catch (e) {
      if (!mounted) return;
      setState(() => _setupError = e.hint ?? "We couldn't mark setup done. Please try again.");
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(payoutsProvider);
    final error = value.hasValue ? null : value.error;
    if (error is PoolrRpcException && error.code == 'NOT_ALLOWED') {
      return const PortalPage(children: [_Heading(), SizedBox(height: 20), _NotAllowedCard()]);
    }
    return AsyncPage(
      value: value,
      onRetry: () => ref
        ..invalidate(payoutsProvider)
        ..invalidate(bankCheckProvider),
      data: _page,
    );
  }

  Widget _page(PayoutsData data) {
    final hold = data.hold;
    final rows = [
      for (final r in data.payouts)
        _setupDone && r.status == PayoutStatus.heldUntilDelivery ? r.withStatus(PayoutStatus.scheduled) : r,
    ];
    final upcoming = rows.where((r) => r.status != PayoutStatus.paid).toList();
    final next = upcoming.isNotEmpty ? upcoming[0] : null;
    final after = upcoming.length > 1 ? upcoming[1] : null;
    final cur = data.currency;
    final pausedUntil = data.pausedUntil;
    final reserve = data.newVendorReserve;

    String m(int minor) => moneyExact(minor, currency: cur);

    final tiles = <Widget>[
      if (next != null)
        _Tile(
          kicker: 'Next payout · ${payoutDateLong(next.scheduledFor)}',
          value: m(next.amountMinor),
          note: pausedUntil != null
              ? 'Paused until ${payoutDateLong(pausedUntil)}'
              : 'On its way to ${data.bankAccount?.masked ?? 'your bank account'}',
          noteColor: pausedUntil != null ? PoolrColors.amber : PoolrColors.green,
          noteBold: true,
        ),
      if (after != null)
        _Tile(
          kicker: 'After that · ${payoutDateLong(after.scheduledFor)}',
          value: m(after.amountMinor),
          note: 'Scheduled',
        ),
      if (hold != null)
        _setupDone
            ? _Tile(kicker: 'Held until delivery', value: m(0), note: 'Nothing held right now')
            : _Tile(
                kicker: 'Held until delivery',
                value: m(data.heldUntilDeliveryMinor),
                note: '${hold.poolName} pool · see below',
                noteColor: PoolrColors.amber,
                noteBold: true,
              ),
      if (reserve != null)
        _Tile(
          kicker: 'New vendor reserve',
          value: m(reserve.heldMinor),
          note: '${reserve.percent}% held for your first 90 days · released ${dayMonth(reserve.releaseOn)}',
        )
      else
        _Tile(
          kicker: 'Poolr Protection Reserve',
          value: m(data.protectionReserveMinor),
          note: data.strikeCount == 0 ? 'You have no strikes, so nothing is held back' : 'Held for 6 months',
        ),
    ];

    final left = <Widget>[
      _ScheduleCard(rows: rows, feePercent: data.feePercent, currency: cur),
      if (hold != null)
        _HeldCard(
          hold: hold,
          amount: m(hold.amountMinor),
          setupDone: _setupDone || _sending,
          error: _setupError,
          onSetupDone: () => _markSetupDone(hold),
        ),
    ];
    // TODO(contract): held_by_problem_reports_minor has no place on the board.
    final right = <Widget>[const _HowHoldsCard(), const _FasterCard(), _BankCard(account: data.bankAccount)];

    return PortalPage(
      children: [
        const _Heading(),
        if (pausedUntil != null) ...[
          const SizedBox(height: 20),
          NoticeBox(
            tone: NoticeTone.warning,
            child: Text(
              'Payouts paused until ${payoutDateLong(pausedUntil)} while we check your new bank account.',
              style: PoolrType.bodySm.copyWith(color: PoolrColors.amberInk, fontWeight: FontWeight.w700),
            ),
          ),
        ],
        const SizedBox(height: 20),
        _TileGrid(children: tiles),
        const SizedBox(height: 20),
        _Columns(left: left, right: right),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Payouts', style: PortalType.kicker),
      const SizedBox(height: 2),
      Semantics(header: true, child: Text('When you get paid', style: PortalType.pageTitle)),
      const SizedBox(height: 6),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Text(
          'Poolr collects from members, takes its fee and pays you on a fixed date. '
          'Every amount below shows exactly when it lands and why.',
          style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5),
        ),
      ),
    ],
  );
}

/// Summary tiles: as many 220+ wide columns as fit, equal height per row
/// (CSS grid auto-fit minmax(220px, 1fr), gap 16).
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const gap = 16.0;
      final cols = ((c.maxWidth + gap) ~/ (220 + gap)).clamp(1, children.length);
      final rows = <Widget>[];
      for (var i = 0; i < children.length; i += cols) {
        if (rows.isNotEmpty) rows.add(const SizedBox(height: gap));
        rows.add(
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = 0; j < cols; j++) ...[
                  if (j > 0) const SizedBox(width: gap),
                  Expanded(child: i + j < children.length ? children[i + j] : const SizedBox()),
                ],
              ],
            ),
          ),
        );
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
    },
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.kicker,
    required this.value,
    required this.note,
    this.noteColor = PoolrColors.slate,
    this.noteBold = false,
  });

  final String kicker;
  final String value;
  final String note;
  final Color noteColor;
  final bool noteBold;

  @override
  Widget build(BuildContext context) => PortalCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(kicker, style: PortalType.kicker.copyWith(height: 1.3)),
        const SizedBox(height: 4),
        Text(value, style: PortalType.big),
        const SizedBox(height: 6),
        Text(
          note,
          style: PoolrType.caption.copyWith(
            color: noteColor,
            fontWeight: noteBold ? FontWeight.w700 : null,
            height: 1.3,
          ),
        ),
      ],
    ),
  );
}

/// Two columns (3:2, basis 560 and 320, gap 20) that stack when narrow.
class _Columns extends StatelessWidget {
  const _Columns({required this.left, required this.right});

  final List<Widget> left;
  final List<Widget> right;

  static List<Widget> _gapped(List<Widget> w) => [
    for (var i = 0; i < w.length; i++) ...[if (i > 0) const SizedBox(height: 16), w[i]],
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const gap = 20.0;
      if (c.maxWidth < 560 + 320 + gap) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [..._gapped(left), const SizedBox(height: 16), ..._gapped(right)],
        );
      }
      final extra = c.maxWidth - 560 - 320 - gap;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 560 + extra * 3 / 5,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _gapped(left)),
          ),
          const SizedBox(width: gap),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _gapped(right)),
          ),
        ],
      );
    },
  );
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.rows, required this.feePercent, required this.currency});

  final List<PayoutRow> rows;
  final int? feePercent;
  final String currency;

  @override
  Widget build(BuildContext context) {
    String m(int minor) => moneyExact(minor, currency: currency);
    final th = PortalType.th;
    final td = PoolrType.bodySm;
    Widget head(String t) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Text(t, style: th, softWrap: false),
    );
    Widget cell(Widget child, {double vertical = 12}) => Padding(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: vertical),
      child: child,
    );
    Widget text(String t, {bool bold = false}) =>
        cell(Text(t, style: bold ? td.copyWith(fontWeight: FontWeight.w700) : td, softWrap: false));

    final table = Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: PoolrColors.line)),
          ),
          children: [
            head('Date'),
            head('What'),
            head('Members paid'),
            head(feePercent == null ? 'Poolr fee' : 'Poolr fee ($feePercent%)'),
            head('You receive'),
            head('Status'),
          ],
        ),
        for (final r in rows)
          TableRow(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: PoolrColors.divider)),
            ),
            children: [
              text(payoutDateShort(r.scheduledFor)),
              text(r.description),
              text(m(r.membersPaidMinor)),
              text('−${m(r.feeMinor)}'),
              if (r.reserveMinor > 0)
                cell(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m(r.amountMinor), style: td.copyWith(fontWeight: FontWeight.w700), softWrap: false),
                      Text('${m(r.reserveMinor)} reserve', style: PoolrType.small, softWrap: false),
                    ],
                  ),
                )
              else
                text(m(r.amountMinor), bold: true),
              // The board's pill is inline, so its padding does not make the row taller.
              cell(Align(alignment: Alignment.centerLeft, child: _Pill(r.status)), vertical: 10),
            ],
          ),
      ],
    );

    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Semantics(header: true, child: Text('Payout schedule', style: PortalType.cardTitle)),
              // TODO(contract): no statement RPC yet; the link stays and does nothing.
              PoolrLink(label: 'Download statement (CSV)', onPressed: () {}),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: c.maxWidth),
                child: table,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.status);

  final PayoutStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      PayoutStatus.sent || PayoutStatus.paid => (PoolrColors.greenTint, PoolrColors.green),
      PayoutStatus.scheduled => (PoolrColors.goodTint, PoolrColors.blue),
      PayoutStatus.heldUntilDelivery || PayoutStatus.paused => (PoolrColors.amberTint, PoolrColors.amber),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(status.label, softWrap: false, style: PoolrType.strong.copyWith(fontSize: 12, color: fg)),
    );
  }
}

/// Support can't see payouts (`vendor_payouts` answers NOT_ALLOWED).
class _NotAllowedCard extends StatelessWidget {
  const _NotAllowedCard();

  @override
  Widget build(BuildContext context) => PortalCard(
    child: Text(
      'Only the owner and finance can see payouts.',
      style: PoolrType.bodySm.copyWith(color: PoolrColors.ink),
    ),
  );
}

final _para = PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.6);

class _HeldCard extends StatelessWidget {
  const _HeldCard({
    required this.hold,
    required this.amount,
    required this.setupDone,
    required this.onSetupDone,
    this.error,
  });

  final DeliveryHold hold;
  final String amount;
  final bool setupDone;
  final VoidCallback onSetupDone;
  final String? error;

  @override
  Widget build(BuildContext context) => PortalCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text('Why $amount is held', style: PortalType.cardTitle)),
        const SizedBox(height: 8),
        Text(
          '${hold.memberName} joined the ${hold.poolName} pool on ${dayMonth(hold.joinedOn)}. '
          "Poolr pays you once they confirm you've set them up, or 7 days after your setup date if they say "
          'nothing. That protects members without slowing down vendors who deliver.',
          style: _para,
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _SmallButton(label: 'Mark setup done', primary: true, onPressed: setupDone ? null : onSetupDone),
            _SmallButton(label: 'Message ${hold.memberName}', onPressed: () => context.go(Routes.pool(hold.poolId))),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 10),
          Text(
            error!,
            style: PoolrType.bodySm.copyWith(color: PoolrColors.red, fontWeight: FontWeight.w700),
          ),
        ],
      ],
    ),
  );
}

/// The board's small buttons: 14 bold, 10 radius, 16 side padding, 44 high.
class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.label, required this.onPressed, this.primary = false});

  final String label;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final bg = primary ? PoolrColors.blue : PoolrColors.white;
    return Semantics(
      button: true,
      enabled: enabled,
      child: SizedBox(
        height: 44,
        child: Material(
          color: enabled ? bg : bg.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: primary ? BorderSide.none : const BorderSide(color: PoolrColors.field),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: PoolrType.strong.copyWith(fontSize: 14, color: primary ? PoolrColors.white : PoolrColors.blue),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HowHoldsCard extends StatelessWidget {
  const _HowHoldsCard();

  static const _points = [
    'Before your first payout, the person managing payouts verifies with an ID photo and a selfie '
        '(once, about 2 minutes).',
    'New vendors: first payout 30 days after first delivery.',
    'After that: paid weekly, every Tuesday.',
    "If a member flags a problem, only that member's payment pauses while we look.",
    'From a third strike, a share of each payout goes into the Protection Reserve for 6 months, '
        'then comes back to you.',
  ];

  @override
  Widget build(BuildContext context) {
    final style = PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.7);
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text('How holds work', style: PortalType.cardTitle)),
          const SizedBox(height: 10),
          for (final p in _points)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 18, child: Text('•', style: style)),
                Expanded(child: Text(p, style: style)),
              ],
            ),
        ],
      ),
    );
  }
}

class _FasterCard extends StatelessWidget {
  const _FasterCard();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: PoolrColors.greenTint,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: PoolrColors.greenTintBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Get paid faster', style: PortalType.cardTitle.copyWith(color: PoolrColors.green)),
        ),
        const SizedBox(height: 8),
        Text(
          "At Outstanding your fee drops to 7% and payouts move to every 2 days. You're 11 points away.",
          style: PoolrType.bodySm.copyWith(height: 1.6),
        ),
        const SizedBox(height: 10),
        PoolrLink(label: 'See your inspection', onPressed: () => context.go(Routes.inspections)),
      ],
    ),
  );
}

class _BankCard extends StatelessWidget {
  const _BankCard({required this.account});

  /// Null until the bank account is known: the bank line is left out.
  final PayoutBankAccount? account;

  @override
  Widget build(BuildContext context) {
    final body = PoolrType.bodySm.copyWith(height: 1.6);
    final account = this.account;
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text('Bank account', style: PortalType.cardTitle)),
          const SizedBox(height: 10),
          if (account != null) ...[
            Text('${account.masked} · ${account.accountHolder}', style: body),
            // Poolr's bank check, in the contract's words (nothing for no_bank).
            BankCheckLine(style: PortalType.kicker.copyWith(height: 1.6, fontWeight: FontWeight.w700)),
            Text('One business, one bank account.', style: PortalType.kicker.copyWith(height: 1.6)),
            const SizedBox(height: 10),
          ],
          Text("VAT invoices for Poolr's fee", style: body),
          // TODO(contract): no invoice RPC yet; the link stays and does nothing.
          PoolrLink(label: 'Download November invoice', onPressed: () {}),
        ],
      ),
    );
  }
}
