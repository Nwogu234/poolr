import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

/// Building blocks shared by every admin page, measured from the admin
/// boards (A1 to A7). Page-specific widgets live with their page.

/// Kicker, page title and the grey line under it ("Risk queue" /
/// "12 things waiting" / "Sorted by risk...").
class AdminPageHeader extends StatelessWidget {
  const AdminPageHeader({super.key, required this.kicker, required this.title, this.subtitle});

  final String kicker;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(kicker, style: AdminText.k),
        const SizedBox(height: 2),
        Semantics(header: true, child: Text(title, style: AdminText.h1)),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Text(subtitle!, style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5)),
          ),
        ],
      ],
    );
  }
}

/// Text styles of the admin boards.
abstract final class AdminText {
  /// 13px slate label (`.k`).
  static final k = PoolrType.caption;

  /// Page title: Bricolage 30 extra bold.
  static final h1 = PoolrType.hero.copyWith(fontSize: 30, fontWeight: FontWeight.w800, color: PoolrColors.navy);

  /// Card title: Bricolage 18 bold.
  static final h2 = PoolrType.cardTitle.copyWith(fontSize: 18, color: PoolrColors.navy);

  /// Big number on a figure card (`.big`).
  static final big = PoolrType.hero.copyWith(
    fontSize: 30,
    fontWeight: FontWeight.w800,
    height: 1.1,
    color: PoolrColors.navy,
  );

  /// 14px body text in cards.
  static final body = PoolrType.bodySm.copyWith(color: PoolrColors.navy);
}

/// White card with a 16 radius and 20 padding (`.card`), with an optional
/// 18px title.
class AdminCard extends StatelessWidget {
  const AdminCard({super.key, required this.child, this.title, this.padding = const EdgeInsets.all(20)});

  final String? title;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: PoolrColors.white,
        border: Border.all(color: PoolrColors.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Semantics(header: true, child: Text(title!, style: AdminText.h2)),
            const SizedBox(height: 10),
          ],
          child,
        ],
      ),
    );
  }
}

/// Figure card: small label over a big number ("Overdue" / "2").
class FigureCard extends StatelessWidget {
  const FigureCard({super.key, required this.label, required this.value, this.color = PoolrColors.navy});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AdminText.k),
          const SizedBox(height: 4),
          Text(value, style: AdminText.big.copyWith(color: color)),
        ],
      ),
    );
  }
}

/// Lays children out in equal columns at least [minWidth] wide, wrapping
/// to fewer columns on narrow screens (CSS `auto-fit, minmax(200px, 1fr)`).
class AutoGrid extends StatelessWidget {
  const AutoGrid({super.key, required this.children, this.minWidth = 200, this.gap = 16});

  final List<Widget> children;
  final double minWidth;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = ((c.maxWidth + gap) / (minWidth + gap)).floor().clamp(1, children.length);
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [for (final child in children) SizedBox(width: w, child: child)],
        );
      },
    );
  }
}

/// The two-column page body of A2 to A7: a wide left column (flex 3, at
/// least 520) and a narrow right one (flex 2, at least 320) that drops
/// below the left one when the screen is too narrow for both.
class TwoColumns extends StatelessWidget {
  const TwoColumns({super.key, required this.left, required this.right, this.gap = 20});

  final List<Widget> left;
  final List<Widget> right;
  final double gap;

  @override
  Widget build(BuildContext context) {
    Widget column(List<Widget> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(height: 16), items[i]],
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 520 + 320 + gap) {
          return column([...left, ...right]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: column(left)),
            SizedBox(width: gap),
            Expanded(flex: 2, child: column(right)),
          ],
        );
      },
    );
  }
}

/// A board table: bold 12px slate headings, 14px cells, hairlines between
/// rows. Scrolls sideways inside its card when it does not fit.
class AdminTable extends StatelessWidget {
  const AdminTable({super.key, required this.columns, required this.rows, this.bodyStyle});

  final List<String> columns;
  final List<List<Widget>> rows;
  final TextStyle? bodyStyle;

  @override
  Widget build(BuildContext context) {
    final style = bodyStyle ?? AdminText.body;
    // Body rows are at least 45 high (12 + 20 + 12 on the boards) with the
    // content centred, so a 44-high link fits without growing the row.
    Widget cell(Widget child, {required bool head}) => head
        ? Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8), child: child)
        : ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 45),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Align(alignment: Alignment.centerLeft, widthFactor: 1, heightFactor: 1, child: child),
            ),
          );
    final table = Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: PoolrColors.line)),
          ),
          children: [
            for (final c in columns)
              cell(
                Text(c, style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.slate), softWrap: false),
                head: true,
              ),
          ],
        ),
        for (final r in rows)
          TableRow(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: PoolrColors.divider)),
            ),
            children: [
              for (final c in r) cell(DefaultTextStyle.merge(style: style, softWrap: false, child: c), head: false),
            ],
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: c.maxWidth),
          child: table,
        ),
      ),
    );
  }
}

/// Small coloured pill used in admin tables ("High", "Pass", "Live").
/// Same look as [StatusPill], with the admin boards' 3x10 padding.
class AdminPill extends StatelessWidget {
  const AdminPill(this.label, {super.key, this.tone = PillTone.blue});

  final String label;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      PillTone.neutral => (PoolrColors.mist, PoolrColors.slate),
      PillTone.blue => (PoolrColors.goodTint, PoolrColors.blue),
      PillTone.green => (PoolrColors.greenTint, PoolrColors.green),
      PillTone.amber => (PoolrColors.amberTint, PoolrColors.amber),
      PillTone.red => (PoolrColors.redTint, PoolrColors.red),
      PillTone.navy => (PoolrColors.navy, PoolrColors.white),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
      child: Text(label, style: PoolrType.strong.copyWith(fontSize: 12, color: fg), softWrap: false),
    );
  }
}

/// Grade pill as the admin tables show it (text only, tinted).
class AdminGradePill extends StatelessWidget {
  const AdminGradePill(this.grade, {super.key});

  final StampGrade grade;

  @override
  Widget build(BuildContext context) => AdminPill(
    grade.label,
    tone: switch (grade) {
      StampGrade.outstanding => PillTone.green,
      StampGrade.good => PillTone.blue,
      StampGrade.requiresImprovement => PillTone.amber,
      StampGrade.inadequate => PillTone.red,
      StampGrade.vetted => PillTone.neutral,
    },
  );
}

/// Bold blue text link ("Open", "Change slots").
class AdminLink extends StatelessWidget {
  const AdminLink(this.label, {super.key, required this.onPressed, this.fontSize = 14, this.semanticLabel});

  final String label;
  final VoidCallback? onPressed;
  final double fontSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PoolrSpace.tap),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text(
              label,
              style: PoolrType.strong.copyWith(fontSize: fontSize, color: PoolrColors.blue),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-width blue action at the foot of a decision card ("Send to
/// Clearcall", "Approve and send"): 12 padding, 10 radius, bold 15.
class AdminPrimaryButton extends StatelessWidget {
  const AdminPrimaryButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Material(
        color: onPressed == null ? PoolrColors.faint : PoolrColors.blue,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          hoverColor: PoolrColors.deepBlue,
          child: Semantics(
            button: true,
            enabled: onPressed != null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: PoolrSpace.tap),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: PoolrType.strong.copyWith(fontSize: 15, color: PoolrColors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A radio choice drawn as a bordered row, as in the Decision cards (A2,
/// A4). The selected one has a 1.5 blue border and a pale blue fill.
class ChoiceTile<T> extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.value,
    required this.groupValue,
    required this.label,
    required this.onChanged,
  });

  final T value;
  final T? groupValue;
  final String label;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = value == groupValue;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? PoolrColors.paleBlue : PoolrColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? PoolrColors.blue : PoolrColors.field, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onChanged(value),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                _RadioDot(selected: selected),
                const SizedBox(width: 10),
                Expanded(child: Text(label, style: AdminText.body)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RadioDot extends StatelessWidget {
  const _RadioDot({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    width: 16,
    height: 16,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: selected ? PoolrColors.blue : PoolrColors.slate, width: selected ? 5 : 1.5),
    ),
  );
}

/// Multi-line text box with the boards' field border (decision notes).
class AdminTextArea extends StatelessWidget {
  const AdminTextArea({super.key, required this.controller, required this.label, this.height = 80, this.hint});

  final TextEditingController controller;

  /// Read out by screen readers; the boards show no visible label.
  final String label;
  final String? hint;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: TextField(
        controller: controller,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        style: AdminText.body,
        decoration: InputDecoration(
          hintText: hint,
          semanticCounterText: label,
          contentPadding: const EdgeInsets.all(12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: PoolrColors.field),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: PoolrColors.field),
          ),
        ),
      ),
    );
  }
}

/// Small centred number box used in tables and rules (56 wide, 34 high).
class SmallInput extends StatelessWidget {
  const SmallInput({super.key, required this.controller, required this.label, this.width = 56, this.onChanged});

  final TextEditingController controller;
  final String label;
  final double width;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: PoolrColors.field),
    );
    return SizedBox(
      width: width,
      height: 34,
      child: Semantics(
        textField: true,
        label: label,
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          textAlign: TextAlign.center,
          style: AdminText.body,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(borderSide: const BorderSide(color: PoolrColors.blue, width: 1.5)),
          ),
        ),
      ),
    );
  }
}

/// Filter pill above a table ("All 12", "Disputes 4"). The selected one is
/// navy with white bold text.
class FilterPill extends StatelessWidget {
  const FilterPill({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // The pill is drawn 29 high as on the boards; the tap area around it
    // is 44 high.
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PoolrSpace.tap, minWidth: PoolrSpace.tap),
          child: Center(widthFactor: 1, child: _pill()),
        ),
      ),
    );
  }

  Widget _pill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: ShapeDecoration(
        color: selected ? PoolrColors.navy : PoolrColors.white,
        shape: StadiumBorder(side: selected ? BorderSide.none : const BorderSide(color: PoolrColors.field)),
      ),
      child: Text(
        label,
        style: PoolrType.bodySm.copyWith(
          fontSize: 13,
          color: selected ? PoolrColors.white : PoolrColors.navy,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
        ),
      ),
    );
  }
}

/// Country shown as its two-letter code. The boards use flag emoji, which
/// Flutter Web cannot draw reliably without a 10 MB emoji font.
class CountryCode extends StatelessWidget {
  const CountryCode(this.codes, {super.key});

  /// e.g. ['UK'] or ['UK', 'US'].
  final List<String> codes;

  @override
  Widget build(BuildContext context) => Text(codes.join(' · '));
}

/// The scrolling page body inside the shell: 28/32 padding.
class AdminPage extends StatelessWidget {
  const AdminPage({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}
