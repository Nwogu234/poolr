import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../shell/portal_shell.dart';

/// Type sizes the vendor boards use on top of the member app's.
abstract final class PortalType {
  /// Page title (h1, 30 extra bold).
  static final pageTitle = PoolrType.title.copyWith(fontSize: 30, letterSpacing: 0, height: 1.15);

  /// Card heading (h2, 18 bold).
  static final cardTitle = PoolrType.cardTitle.copyWith(fontSize: 18);

  /// Big figure in a card ("90%", "Good", 30 extra bold).
  static final big = PoolrType.title.copyWith(fontSize: 30, letterSpacing: 0, height: 1.1);

  /// Small grey label above a figure (13).
  static final kicker = PoolrType.caption;

  /// Table header (12 bold slate).
  static final th = PoolrType.small.copyWith(fontWeight: FontWeight.w700);
}

/// The scrolling content area of a portal page: 28/32 padding on a
/// computer, 20 on a phone, mist background from the shell.
class PortalPage extends StatelessWidget {
  const PortalPage({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final phone = isPhone(context);
    return SingleChildScrollView(
      padding: phone ? const EdgeInsets.fromLTRB(20, 8, 20, 24) : const EdgeInsets.fromLTRB(32, 28, 32, 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

/// Small grey line above a page title, then the title ("Saturday 5
/// December" / "Good evening, Payflow"), with an optional action on the
/// right and an optional intro paragraph below.
class PortalHeading extends StatelessWidget {
  const PortalHeading({super.key, this.kicker, required this.title, this.intro, this.action});

  final String? kicker;
  final String title;
  final String? intro;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (kicker != null) Text(kicker!, style: PortalType.kicker),
        if (kicker != null) const SizedBox(height: 2),
        Semantics(header: true, child: Text(title, style: PortalType.pageTitle)),
        if (intro != null) ...[
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Text(intro!, style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5)),
          ),
        ],
      ],
    );
    if (action == null) return text;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 12,
      runSpacing: 12,
      children: [text, action!],
    );
  }
}

/// White card, 1px Line border, 16 radius, 20 padding, with an optional
/// h2 title and a trailing link on the title row.
class PortalCard extends StatelessWidget {
  const PortalCard({
    super.key,
    this.title,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color = PoolrColors.white,
  });

  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PoolrColors.line),
      ),
      child: title == null
          ? child
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Semantics(header: true, child: Text(title!, style: PortalType.cardTitle)),
                    ),
                    ?trailing,
                  ],
                ),
                const SizedBox(height: 10),
                child,
              ],
            ),
    );
  }
}

/// Pounds with pence, as the payout boards show them ("£1,026.00").
String moneyExact(int minor, {String currency = 'GBP'}) =>
    NumberFormat.simpleCurrency(locale: 'en_GB', name: currency, decimalDigits: 2).format(minor / 100);

/// Pounds without pence when whole ("£38"), with pence otherwise.
String money(int minor, {String currency = 'GBP'}) => NumberFormat.simpleCurrency(
  locale: 'en_GB',
  name: currency,
  decimalDigits: minor % 100 == 0 ? 0 : 2,
).format(minor / 100);
