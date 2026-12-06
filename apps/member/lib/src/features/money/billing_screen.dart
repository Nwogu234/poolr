import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/async_page.dart';
import '../../common/confirm_its_you.dart';
import '../../common/dates.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'billing_providers.dart';

/// Board "Payments and VAT invoices": this year's totals, charges coming
/// up, paid charges with their VAT invoices, and where invoices go.
class BillingScreen extends ConsumerWidget {
  const BillingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<BillingOverview>(
      value: ref.watch(billingOverviewProvider),
      background: PoolrColors.mist,
      builder: (o) => _BillingBody(overview: o),
    );
  }
}

/// "£24.00": the board always shows pence on charges.
String _amount(MoneyFormat f, Money m) =>
    NumberFormat.simpleCurrency(locale: f.locale, name: m.currency, decimalDigits: 2).format(m.minor / 100);

/// Brand and last 4 only ("Visa ·· 4242"); full card numbers never reach the app.
String _card(BuildContext context, PaymentCard card) {
  final brand = switch (card.brand) {
    'visa' => 'Visa',
    'mastercard' => 'Mastercard',
    'amex' => 'Amex',
    final other => other.isEmpty ? other : other[0].toUpperCase() + other.substring(1),
  };
  return context.l10n.billingCard(brand, card.last4);
}

class _BillingBody extends ConsumerWidget {
  const _BillingBody({required this.overview});

  final BillingOverview overview;

  void _notYet(BuildContext context) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.notAvailableYet)));

  /// Opens a short-lived link from the backend (`invoice-pdf`), or says it
  /// isn't available yet (mock).
  Future<void> _open(BuildContext context, Future<String?> link) async {
    final url = await link;
    if (!context.mounted) return;
    if (url == null) return _notYet(context);
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _change(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String initial,
    required bool email,
  }) async {
    final l10n = context.l10n;
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _ChangeDialog(title: title, initial: initial, email: email),
    );
    if (value == null || value == initial || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(billingRepositoryProvider);
    final businessId = await ref.read(billingBusinessIdProvider.future);
    if (!context.mounted) return;
    try {
      if (email) {
        // C5: changing where invoices go needs a fresh email code.
        await withReauth(context, ref, () => repo.setInvoiceEmail(businessId, value));
      } else {
        await repo.setVatNumber(businessId, value);
      }
      ref.invalidate(billingOverviewProvider);
    } on Object catch (e) {
      // Backing out of "Confirm it's you" leaves things as they were.
      if (e.toString().contains('REAUTH_REQUIRED')) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.billingChangeFailed)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final s = overview.summary;
    final details = overview.details;
    final repo = ref.read(billingRepositoryProvider);
    final whole = ref.watch(moneyFormatProvider);

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            ScreenHeader(
              title: l10n.billingTitle,
              titleStyle: PoolrType.heading,
              backTooltip: l10n.back,
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.account),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: PoolrColors.navy, borderRadius: BorderRadius.circular(PoolrRadius.card)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _Stat(label: l10n.billingSpentIn(s.year), value: whole.format(s.spent)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Stat(
                          label: l10n.billingSavedVsFull,
                          value: whole.format(s.saved),
                          color: PoolrColors.onBlueMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: PoolrColors.ink,
                    borderRadius: BorderRadius.circular(PoolrRadius.sm),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(PoolrRadius.sm),
                      onTap: () async {
                        final businessId = await ref.read(billingBusinessIdProvider.future);
                        if (!context.mounted) return;
                        await _open(context, repo.yearInvoicesUrl(businessId, s.year));
                      },
                      child: SizedBox(
                        height: 42,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                l10n.billingDownloadYear(s.year),
                                maxLines: 1,
                                style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.white),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (overview.upcoming.isNotEmpty) ...[
              GroupLabel(l10n.billingComingUp),
              _Box(
                children: [
                  for (final c in overview.upcoming)
                    _Row(
                      title: c.vendorName,
                      titleBold: true,
                      subtitle: c.dueAt == null
                          ? l10n.billingWhenPoolStarts
                          : c.card == null
                          ? PoolrDates.dayMonth(c.dueAt!)
                          : l10n.billingDueOnCard(PoolrDates.dayMonth(c.dueAt!), _card(context, c.card!)),
                      trailing: Text(
                        _amount(whole, c.amount),
                        style: PoolrType.strong.copyWith(fontSize: 14, height: 1.3),
                      ),
                    ),
                ],
              ),
            ],
            if (overview.paid.isNotEmpty) ...[
              GroupLabel(l10n.billingPaid),
              _Box(
                children: [
                  for (final c in overview.paid)
                    _Row(
                      title: c.vendorName,
                      titleBold: true,
                      subtitle: _paidLine(context, whole, c),
                      trailing: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_amount(whole, c.amount), style: PoolrType.strong.copyWith(fontSize: 14, height: 1.3)),
                          Semantics(
                            link: true,
                            child: InkWell(
                              onTap: () => _open(context, repo.invoiceUrl(c.chargeId)),
                              child: Text(
                                l10n.billingInvoice,
                                style: PoolrType.strong.copyWith(fontSize: 12, height: 1.3, color: PoolrColors.blue),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
            GroupLabel(l10n.billingInvoiceDetails),
            _Box(
              children: [
                _Row(
                  title: l10n.billingInvoicesSentTo,
                  subtitle: details.invoiceEmail,
                  trailing: PoolrLink(
                    label: l10n.change,
                    onPressed: () => _change(
                      context,
                      ref,
                      title: l10n.billingInvoicesSentTo,
                      initial: details.invoiceEmail,
                      email: true,
                    ),
                  ),
                ),
                _Row(
                  title: l10n.billingVatNumber,
                  subtitle: details.vatNumber ?? '',
                  trailing: PoolrLink(
                    label: l10n.change,
                    onPressed: () => _change(
                      context,
                      ref,
                      title: l10n.billingVatNumber,
                      initial: details.vatNumber ?? '',
                      email: false,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _paidLine(BuildContext context, MoneyFormat money, PaidCharge c) {
    final l10n = context.l10n;
    final date = PoolrDates.dayMonth(c.paidAt);
    if (c.kind == ChargeKind.leaverMonth) return l10n.billingFinalPayment(date);
    final dropped = c.priceDroppedTo;
    if (dropped != null) return l10n.billingPriceDropped(date, money.format(dropped));
    return l10n.billingVatInvoice(date, c.invoiceNumber);
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color = PoolrColors.white});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: PoolrType.small.copyWith(color: PoolrColors.onNavyMuted)),
        Text(value, style: PoolrType.priceLg.copyWith(fontSize: 24, height: 1.3, color: color)),
      ],
    ),
  );
}

/// White group with 14 side padding; hairlines between rows sit inside it.
class _Box extends StatelessWidget {
  const _Box({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    decoration: BoxDecoration(
      color: PoolrColors.white,
      borderRadius: BorderRadius.circular(PoolrRadius.group),
      border: Border.all(color: PoolrColors.line),
    ),
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, color: PoolrColors.divider),
          children[i],
        ],
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.subtitle, required this.trailing, this.titleBold = false});

  final String title;
  final String subtitle;
  final Widget trailing;
  final bool titleBold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: (titleBold ? PoolrType.strong : PoolrType.bodySm).copyWith(fontSize: 14, height: 1.3)),
              if (subtitle.isNotEmpty) Text(subtitle, style: PoolrType.small.copyWith(height: 1.3)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        trailing,
      ],
    ),
  );
}

/// The smallest plain way to change a value the board shows a "Change"
/// link for (the board doesn't show this step).
class _ChangeDialog extends StatefulWidget {
  const _ChangeDialog({required this.title, required this.initial, required this.email});

  final String title;
  final String initial;
  final bool email;

  @override
  State<_ChangeDialog> createState() => _ChangeDialogState();
}

class _ChangeDialogState extends State<_ChangeDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_form.currentState?.validate() != true) return;
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.title),
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          keyboardType: widget.email ? TextInputType.emailAddress : TextInputType.text,
          autofillHints: widget.email ? const [AutofillHints.email] : null,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _save(),
          style: PoolrType.bodyMd,
          validator: (v) {
            final t = (v ?? '').trim();
            if (!widget.email) return t.isEmpty ? '' : null;
            return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t) ? null : l10n.billingEmailInvalid;
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.billingCancel)),
        TextButton(onPressed: _save, child: Text(l10n.billingSave)),
      ],
    );
  }
}
