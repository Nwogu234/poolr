import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/portal_widgets.dart';
import '../../data/backend.dart';
import 'deal_data.dart';
import 'deal_repository.dart';

/// Board V3. Deals and pricing: the vendor sets the price per pool size and
/// sees how members will see it and what they would earn.
class DealScreen extends ConsumerWidget {
  const DealScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage(
      value: ref.watch(vendorDealProvider),
      onRetry: () => ref.invalidate(vendorDealProvider),
      data: (record) => record == null ? const _NoDeal() : _DealEditor(key: ValueKey(record.productId), record: record),
    );
  }
}

/// A vendor with no product yet (not on the board).
class _NoDeal extends StatelessWidget {
  const _NoDeal();

  @override
  Widget build(BuildContext context) {
    return PortalPage(
      children: [
        Text('Deals and pricing', style: PortalType.kicker),
        const SizedBox(height: 2),
        Semantics(header: true, child: Text('Your deal', style: PortalType.pageTitle.copyWith(height: 1.22))),
        const SizedBox(height: 20),
        PortalCard(
          child: Text(
            "You don't have a deal on Poolr yet.",
            style: PoolrType.bodySm.copyWith(color: PoolrColors.slate),
          ),
        ),
      ],
    );
  }
}

class _DealEditor extends ConsumerStatefulWidget {
  const _DealEditor({super.key, required this.record});

  final DealRecord record;

  @override
  ConsumerState<_DealEditor> createState() => _DealScreenState();
}

/// Pool sizes with their own price field on the board.
const _tierSeats = [3, 4, 5];

class _DealScreenState extends ConsumerState<_DealEditor> {
  late final VendorDeal _deal = widget.record.deal;

  /// Normal price, then the 3, 4 and 5 business prices.
  late final List<TextEditingController> _priceFields = [
    for (final minor in _prices) TextEditingController(text: money(minor, currency: _deal.currency)),
  ];

  /// The last valid price of each field, in pence.
  late final List<int> _prices = [_deal.normalPriceMinor, for (final seats in _tierSeats) _startingPrice(seats)];

  /// The stored price for [seats], or for the nearest size that has one
  /// when the deal has no tier there (a pool that starts at 4 has no 3
  /// price).
  int _startingPrice(int seats) {
    final tiers = _deal.tierPricesMinor;
    for (var n = seats; n <= 5; n++) {
      if (tiers[n] != null) return tiers[n]!;
    }
    for (var n = seats - 1; n >= 2; n--) {
      if (tiers[n] != null) return tiers[n]!;
    }
    return _deal.normalPriceMinor;
  }

  late final List<String> _includes = [..._deal.includes];
  late int _startAt = _deal.startAt;
  int _previewSeats = 3;
  bool _saved = false;
  bool _saving = false;
  String? _priceError;
  int? _errorField;

  /// Why the last save was refused, shown under the button.
  String? _saveError;

  @override
  void dispose() {
    for (final c in _priceFields) {
      c.dispose();
    }
    super.dispose();
  }

  static String _fieldName(int i) => i == 0 ? 'your normal price' : '${_tierSeats[i - 1]} businesses';

  void _onPriceChanged() {
    String? error;
    int? errorField;
    final parsed = _priceFields.map((c) => parsePounds(c.text)).toList();
    for (var i = 0; i < parsed.length; i++) {
      final value = parsed[i];
      if (value == null) {
        error ??= 'Enter a price in pounds for ${_fieldName(i)}.';
        errorField ??= i;
      } else {
        _prices[i] = value;
      }
    }
    for (var i = 1; i < parsed.length && error == null; i++) {
      final smaller = parsed[i - 1]!;
      if (parsed[i]! > smaller) {
        error =
            'Prices can only go down as a pool grows. The ${_fieldName(i)} price can\'t be '
            'higher than the ${_fieldName(i - 1)} price.';
        errorField = i;
      }
    }
    setState(() {
      _priceError = error;
      _errorField = errorField;
      _saved = false;
      _saveError = null;
    });
  }

  void _changed(VoidCallback change) => setState(() {
    change();
    _saved = false;
    _saveError = null;
  });

  Future<void> _save() async {
    final vendorId = ref.read(currentVendorProvider)?.vendorId;
    if (vendorId == null) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    String? error;
    try {
      await ref
          .read(dealRepositoryProvider)
          .save(
            vendorId: vendorId,
            record: widget.record,
            normalPriceMinor: _prices[0],
            tierPricesMinor: {for (var i = 0; i < _tierSeats.length; i++) _tierSeats[i]: _prices[i + 1]},
            startAt: _startAt,
            includes: [..._includes],
          );
    } catch (e) {
      error = saveErrorText(e);
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = error == null;
      _saveError = error;
    });
    if (error == null) ref.invalidate(vendorDealProvider);
  }

  @override
  Widget build(BuildContext context) {
    final left = [
      _priceCard(),
      _termsCard(),
      _IncludedCard(items: _includes, onAdd: (item) => _changed(() => _includes.add(item))),
    ];
    final right = [
      _previewCard(),
      _earnCard(),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PoolrButton(
            label: 'Save changes',
            height: 50,
            onPressed: _saved || _saving || _priceError != null ? null : _save,
          ),
          const SizedBox(height: 8),
          Text(
            'Changes apply to new pools. Live pools keep the price they joined at.',
            textAlign: TextAlign.center,
            style: PoolrType.small,
          ),
          if (_saveError != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                _saveError!,
                textAlign: TextAlign.center,
                style: PoolrType.caption.copyWith(color: PoolrColors.red, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    ];

    // The board's text uses the fonts' natural line height, not the theme's.
    return DefaultTextStyle(
      style: PoolrType.bodySm,
      child: PortalPage(
        children: [
          Text('Deals and pricing', style: PortalType.kicker),
          const SizedBox(height: 2),
          Semantics(
            header: true,
            child: Text('Your ${_deal.name} deal', style: PortalType.pageTitle.copyWith(height: 1.22)),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Text(
                "You set the price. Poolr's fee comes out of it, and members always see one all-in price with no extras.",
                style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              Widget column(List<Widget> cards) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(height: 16), cards[i]],
                ],
              );
              // flex: 3 1 520px and 2 1 340px with a 20 gap, wrapping when they do not fit.
              if (w < 520 + 340 + 20) return column([...left, ...right]);
              final spare = w - 880;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 520 + spare * 3 / 5, child: column(left)),
                  const SizedBox(width: 20),
                  SizedBox(width: 340 + spare * 2 / 5, child: column(right)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _priceCard() {
    const labels = ['Your normal price', '3 businesses', '4 businesses', '5 businesses'];
    return _Card(
      title: 'Price per business, per month',
      gap: 14,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            // grid: repeat(auto-fit, minmax(120px, 1fr)), gap 12.
            final cols = math.max(1, math.min(4, ((constraints.maxWidth + 12) / 132).floor()));
            final cellWidth = (constraints.maxWidth - 12 * (cols - 1)) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (var i = 0; i < 4; i++)
                  SizedBox(
                    width: cellWidth,
                    child: _PriceField(
                      label: labels[i],
                      controller: _priceFields[i],
                      onChanged: (_) => _onPriceChanged(),
                      filled: i == 0,
                      highlighted: i > 0 && _tierSeats[i - 1] == _previewSeats,
                      error: _errorField == i,
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text('Includes VAT. Prices can only go down as a pool grows, never up.', style: PoolrType.caption),
        if (_priceError != null) ...[
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            child: Text(
              _priceError!,
              style: PoolrType.caption.copyWith(color: PoolrColors.red, fontWeight: FontWeight.w700),
            ),
          ),
        ],
        const SizedBox(height: 9),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 5,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 5),
              child: Text('Pool starts when', style: PoolrType.strong.copyWith(fontSize: 14)),
            ),
            for (final n in [2, 3, 4, 5])
              _Choice(
                label: '$n',
                semanticLabel: 'Pool starts when $n businesses have joined',
                selected: _startAt == n,
                selectedColor: PoolrColors.blue,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                style: PoolrType.bodySm,
                outer: const EdgeInsets.all(5),
                onTap: () => _changed(() => _startAt = n),
              ),
            Text('businesses have joined. Everyone is charged then. Max 5 per pool.', style: PoolrType.caption),
          ],
        ),
      ],
    );
  }

  Widget _termsCard() {
    final terms = [
      ('Pool type', 'Monthly, recurring'),
      ('Pool length', '${_deal.termMonths} months, then ${money(_deal.priceAfterMinor, currency: _deal.currency)}'),
      ('Notice to leave', '${_deal.noticeDays} days, or free if seat taken'),
      ('Starts when', '$_startAt businesses join'),
    ];
    return _Card(
      title: "Terms, from Poolr's templates",
      gap: 14,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            // grid: repeat(auto-fit, minmax(200px, 1fr)), gap 12; each row as tall as its tallest cell.
            final cols = math.max(1, math.min(4, ((constraints.maxWidth + 12) / 212).floor()));
            final rows = <Widget>[];
            for (var start = 0; start < terms.length; start += cols) {
              final cells = <Widget>[];
              for (var c = 0; c < cols; c++) {
                if (c > 0) cells.add(const SizedBox(width: 12));
                final i = start + c;
                cells.add(Expanded(child: i < terms.length ? _TermTile(terms[i].$1, terms[i].$2) : const SizedBox()));
              }
              if (rows.isNotEmpty) rows.add(const SizedBox(height: 12));
              rows.add(
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
                ),
              );
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
          },
        ),
        const SizedBox(height: 12),
        Text(
          "There's no field for setup fees or extras. If something costs more, it has to be in the price.",
          style: PoolrType.caption,
        ),
      ],
    );
  }

  Widget _previewCard() {
    final normal = _prices[0];
    final price = _prices[_tierSeats.indexOf(_previewSeats) + 1];
    final savePct = normal <= 0 ? 0 : ((normal - price) * 100 / normal).round();
    return _Card(
      title: 'How members will see it',
      gap: 12 - 7,
      children: [
        Row(
          children: [
            for (final n in _tierSeats)
              _Choice(
                label: '$n in',
                semanticLabel: 'Preview with $n businesses in the pool',
                selected: _previewSeats == n,
                selectedColor: PoolrColors.navy,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                style: PoolrType.caption.copyWith(color: PoolrColors.navy),
                outer: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
                onTap: () => setState(() => _previewSeats = n),
              ),
          ],
        ),
        const SizedBox(height: 14 - 7),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 394),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: PoolrColors.line),
              borderRadius: BorderRadius.circular(PoolrRadius.card),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: PoolrColors.navy,
                        borderRadius: BorderRadius.circular(PoolrRadius.md),
                      ),
                      child: ExcludeSemantics(
                        child: Text(
                          _deal.name.substring(0, 1),
                          style: PoolrType.title.copyWith(fontSize: 19, letterSpacing: 0, color: PoolrColors.white),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_deal.name, style: PoolrType.strong.copyWith(fontSize: 16)),
                          Text(_deal.summary, style: PoolrType.caption),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _GradePill(_deal.grade),
                  ],
                ),
                const SizedBox(height: 12),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: money(price, currency: _deal.currency)),
                      TextSpan(
                        text: ' /month, all in',
                        style: PoolrType.medium.copyWith(fontSize: 14, color: PoolrColors.slate),
                      ),
                    ],
                  ),
                  style: PoolrType.title.copyWith(fontSize: 26, letterSpacing: 0, height: 1.2),
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: 'Usually ${money(normal, currency: _deal.currency)} · '),
                      TextSpan(
                        text: 'save $savePct%',
                        style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.green),
                      ),
                    ],
                  ),
                  style: PoolrType.caption,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _earnCard() {
    const seats = 5;
    final price = _prices.last;
    final paid = price * seats * _deal.termMonths;
    final fee = (paid * _deal.feeBps / 10000).round();
    final received = paid - fee;
    // One member over two years, after the fee, rounded to the nearest £10.
    final perMember = (price * 24 * (10000 - _deal.feeBps) / 10000 / 1000).round() * 1000;
    String m(int minor) => money(minor, currency: _deal.currency);
    String pct(int bps) => '${(bps / 100).toStringAsFixed(bps % 100 == 0 ? 0 : 1)}%';

    Widget row(String label, String value, {Color? color, bool last = false}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: last ? null : const Border(bottom: BorderSide(color: PoolrColors.divider)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(label, style: PoolrType.bodySm.copyWith(fontSize: last ? 15 : 14)),
          ),
          Text(
            value,
            style: PoolrType.strong.copyWith(fontSize: last ? 15 : 14, color: color),
          ),
        ],
      ),
    );

    return _Card(
      title: "What you'd earn",
      gap: 10,
      children: [
        Text(
          'A full pool of $seats at ${m(price)}, for ${_deal.termMonths} months:',
          style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.5),
        ),
        const SizedBox(height: 6),
        row('Members pay', m(paid)),
        row('Poolr fee at your grade (${pct(_deal.feeBps)})', '−${m(fee)}'),
        row('You receive', m(received), color: PoolrColors.green, last: true),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: PoolrColors.lightBlue, borderRadius: BorderRadius.circular(PoolrRadius.md)),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: _deal.renewalsInTen == null
                      ? 'If members renew, each one is worth about '
                      : 'If ${_deal.renewalsInTen} in 10 members renew, like now, each one is worth about ',
                ),
                TextSpan(
                  text: '${m(perMember)} over 2 years',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: '. Reach Outstanding and your fee drops to ${pct(_deal.outstandingFeeBps)}.'),
              ],
            ),
            style: PoolrType.caption.copyWith(color: PoolrColors.ink, height: 1.5),
          ),
        ),
      ],
    );
  }
}

/// Parses "£38", "38", "£1,200" or "38.50" into pence; null when it is not a
/// price.
int? parsePounds(String text) {
  final cleaned = text.replaceAll('£', '').replaceAll(',', '').trim();
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(cleaned)) return null;
  return (double.parse(cleaned) * 100).round();
}

/// White card with an h2 title and [gap] below it, as the board spaces each card.
class _Card extends StatelessWidget {
  const _Card({required this.title, required this.gap, required this.children});

  final String title;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: PortalType.cardTitle)),
          SizedBox(height: gap),
          ...children,
        ],
      ),
    );
  }
}

/// Bold label above a 46-high price field.
class _PriceField extends StatelessWidget {
  const _PriceField({
    required this.label,
    required this.controller,
    required this.onChanged,
    required this.filled,
    required this.highlighted,
    required this.error,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool filled;
  final bool highlighted;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final border = error
        ? Border.all(color: PoolrColors.red, width: 1.5)
        : highlighted
        ? Border.all(color: PoolrColors.blue, width: 1.5)
        : Border.all(color: PoolrColors.field);
    final style = PoolrType.strong.copyWith(fontSize: 16, letterSpacing: 0, height: 1.25);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.ink)),
        const SizedBox(height: 6),
        Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: filled ? PoolrColors.mist : PoolrColors.white,
            border: border,
            borderRadius: BorderRadius.circular(PoolrRadius.sm),
          ),
          child: Semantics(
            label: label,
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              decoration: const InputDecoration(
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isCollapsed: true,
                contentPadding: EdgeInsets.zero,
              ),
              style: style,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9£.,]'))],
            ),
          ),
        ),
      ],
    );
  }
}

/// A round choice chip (pool size, preview size) with a tap target of at
/// least 44 made from transparent [outer] padding.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.semanticLabel,
    required this.selected,
    required this.selectedColor,
    required this.padding,
    required this.style,
    required this.outer,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final bool selected;
  final Color selectedColor;
  final EdgeInsets padding;
  final TextStyle style;
  final EdgeInsets outer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: outer,
          child: Container(
            padding: selected ? padding + const EdgeInsets.all(1) : padding,
            decoration: BoxDecoration(
              color: selected ? selectedColor : null,
              border: selected ? null : Border.all(color: PoolrColors.field),
              borderRadius: BorderRadius.circular(PoolrRadius.pill),
            ),
            child: Text(
              label,
              style: selected ? style.copyWith(color: PoolrColors.white, fontWeight: FontWeight.w700) : style,
            ),
          ),
        ),
      ),
    );
  }
}

/// Grade pill as the member preview on board V3 draws it (text only).
class _GradePill extends StatelessWidget {
  const _GradePill(this.grade);

  final StampGrade grade;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (grade) {
      StampGrade.outstanding => (PoolrColors.greenTint, PoolrColors.green),
      StampGrade.good => (PoolrColors.goodTint, PoolrColors.blue),
      StampGrade.requiresImprovement => (PoolrColors.amberTint, PoolrColors.amber),
      StampGrade.inadequate => (PoolrColors.redTint, PoolrColors.red),
      StampGrade.vetted => (PoolrColors.white, PoolrColors.blue),
    };
    return Semantics(
      label: 'Poolr grade: ${grade.label}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
        child: Text(grade.label, style: PoolrType.strong.copyWith(fontSize: 12, color: fg)),
      ),
    );
  }
}

class _TermTile extends StatelessWidget {
  const _TermTile(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: PoolrColors.line),
        borderRadius: BorderRadius.circular(PoolrRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: PoolrType.caption),
          Text(value, style: PoolrType.strong.copyWith(fontSize: 14)),
        ],
      ),
    );
  }
}

/// "What's included" chips with a working "+ Add".
class _IncludedCard extends StatefulWidget {
  const _IncludedCard({required this.items, required this.onAdd});

  final List<String> items;
  final ValueChanged<String> onAdd;

  @override
  State<_IncludedCard> createState() => _IncludedCardState();
}

class _IncludedCardState extends State<_IncludedCard> {
  bool _adding = false;
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _submit(String text) {
    final item = text.trim();
    if (item.isNotEmpty) widget.onAdd(item);
    _field.clear();
    setState(() => _adding = false);
  }

  @override
  Widget build(BuildContext context) {
    final chipText = PoolrType.bodySm;
    // Each chip sits in 4px of transparent padding so it is 44 high to tap.
    Widget slot(Widget child) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: child);
    return _Card(
      title: "What's included",
      gap: 12 - 4,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final item in widget.items)
              slot(
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: PoolrColors.mist,
                    borderRadius: BorderRadius.circular(PoolrRadius.pill),
                  ),
                  child: Text(item, style: chipText),
                ),
              ),
            if (_adding)
              slot(
                Container(
                  width: 220,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: PoolrColors.blue, width: 1.5),
                    borderRadius: BorderRadius.circular(PoolrRadius.pill),
                  ),
                  child: TextField(
                    controller: _field,
                    autofocus: true,
                    style: chipText,
                    textInputAction: TextInputAction.done,
                    onSubmitted: _submit,
                    onTapOutside: (_) => _submit(_field.text),
                    decoration: InputDecoration(
                      hintText: "What's included",
                      hintStyle: chipText.copyWith(color: PoolrColors.slate),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isCollapsed: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              )
            else
              Semantics(
                button: true,
                label: 'Add something included',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _adding = true),
                  child: slot(
                    CustomPaint(
                      painter: _DashedPillPainter(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 13.5, vertical: 9.5),
                        child: Text('+ Add', style: chipText.copyWith(color: PoolrColors.slate)),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// 1.5px dashed pill outline in the open-seat grey.
class _DashedPillPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = PoolrColors.seatOpen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = (Offset.zero & size).deflate(0.75);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2)));
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 4, metric.length)), paint);
        d += 7;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPillPainter oldDelegate) => false;
}
