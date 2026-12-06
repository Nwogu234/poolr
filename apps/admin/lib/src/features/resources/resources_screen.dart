import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart' hide ResourceKind;
import 'package:poolr_ui/poolr_ui.dart';

import '../../providers.dart';
import '../../widgets/admin_ui.dart';
import 'resources_data.dart';

/// A6. Resources feed: posts waiting for a person to check them.
class ResourcesScreen extends ConsumerWidget {
  const ResourcesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final country = ref.watch(countryFilterProvider);
    final posts = ref.watch(resourcePostsProvider).where((p) => country == null || p.country == country.code).toList();
    final month = ref.watch(resourcesMonthProvider);
    final money = ref.watch(moneyFormatProvider);

    return AdminPage(
      children: [
        const AdminPageHeader(
          kicker: 'Resources feed',
          title: 'Posts to check',
          subtitle:
              "Members' Resources feed: freebies, new vendors, guides and events. Sponsored posts come only from "
              'vetted vendors and are always labelled.',
        ),
        const SizedBox(height: 20),
        _Columns(
          left: [
            for (final p in posts) _PostCard(key: ValueKey(p.id), post: p),
            if (posts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Nothing to check.', style: AdminText.k),
              ),
          ],
          right: [
            AdminCard(
              title: 'This month',
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _Figure(
                      label: 'Sponsored revenue',
                      value: money.format(Money(month.sponsoredRevenueMinor, month.currency)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Figure(label: 'Posts published', value: '${month.postsPublished}'),
                  ),
                ],
              ),
            ),
            AdminCard(
              title: 'Feed rules',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final r in feedRules) _Bullet(r)],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The board's two columns: `flex: 3 1 520px` and `flex: 2 1 300px` with a
/// 20 gap, so spare width is shared 3:2 on top of 520 and 300. Stacks when
/// both do not fit. (The shared [TwoColumns] splits the whole width 3:2,
/// which comes out 28 narrower on the left than this board.)
class _Columns extends StatelessWidget {
  const _Columns({required this.left, required this.right});

  final List<Widget> left;
  final List<Widget> right;

  static const _gap = 20.0;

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
        final spare = c.maxWidth - 520 - 300 - _gap;
        if (spare < 0) return column([...left, ...right]);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 520 + spare * 3 / 5, child: column(left)),
            const SizedBox(width: _gap),
            Expanded(child: column(right)),
          ],
        );
      },
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: AdminText.k),
      const SizedBox(height: 4),
      Text(value, style: AdminText.big),
    ],
  );
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  static final _style = AdminText.body.copyWith(color: PoolrColors.ink, height: 1.7);

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // The list's disc marker: 5 across, centred on the first line.
      SizedBox(
        width: 18,
        height: 14 * 1.7,
        child: Align(
          alignment: const Alignment(-0.6, 0.1),
          child: Container(
            width: 5,
            height: 5,
            decoration: const BoxDecoration(color: PoolrColors.ink, shape: BoxShape.circle),
          ),
        ),
      ),
      Expanded(child: Text(text, style: _style)),
    ],
  );
}

/// One post to check: pill and meta line, title, body, Claude's check and
/// the actions. All post text is untrusted, so it is plain [Text].
class _PostCard extends ConsumerWidget {
  const _PostCard({super.key, required this.post});

  final ResourcePost post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final money = ref.watch(moneyFormatProvider);
    final p = post;
    final meta = [
      p.from,
      if (p.sponsorPriceMinor != null)
        '${money.format(Money(p.sponsorPriceMinor!, p.currency))} for ${p.sponsorWeeks} weeks',
      p.country,
    ];

    void moderate(ModerationAction action, String message) {
      ref.read(resourcePostsProvider.notifier).moderate(p.id, action);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AdminPill(p.kind.label, tone: p.kind == ResourceKind.sponsored ? PillTone.amber : PillTone.neutral),
                    Text(' · ${meta.join(' · ')}', style: AdminText.k),
                  ],
                ),
              ),
              if (p.submitted != null) ...[const SizedBox(width: 8), Text(p.submitted!, style: AdminText.k)],
            ],
          ),
          const SizedBox(height: 10),
          Text(p.title, style: AdminText.h2),
          const SizedBox(height: 6),
          Text(p.body, style: AdminText.body.copyWith(color: PoolrColors.ink, height: 1.6)),
          if (p.aiCheck != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(10)),
              child: Text(p.aiCheck!, style: AdminText.body.copyWith(fontSize: 13)),
            ),
          ],
          // 12 on the board; the buttons carry 2 of tap area above them.
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: [
              _ActionButton(
                label: 'Publish',
                filled: true,
                onPressed: () => moderate(ModerationAction.publish, 'Published'),
              ),
              if (p.vendorName != null)
                _ActionButton(label: 'Ask a question', color: PoolrColors.blue, onPressed: () => _ask(context, ref)),
              _ActionButton(
                label: 'Reject',
                color: PoolrColors.red,
                onPressed: () => moderate(ModerationAction.reject, 'Rejected'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _ask(BuildContext context, WidgetRef ref) async {
    final vendor = post.vendorName!;
    final question = await showDialog<String>(
      context: context,
      builder: (_) => _AskDialog(vendor: vendor),
    );
    if (question == null || !context.mounted) return;
    ref.read(resourcePostsProvider.notifier).moderate(post.id, ModerationAction.ask, note: question);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Question sent to $vendor')));
  }
}

/// Board button: 10x16 padding, 10 radius, bold 14. Drawn 40 high with a
/// 44-high tap area around it.
class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onPressed, this.filled = false, this.color});

  final String label;

  /// null draws the button faded and disabled.
  final VoidCallback? onPressed;
  final bool filled;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    final button = Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Material(
            color: filled ? PoolrColors.blue : PoolrColors.white,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: filled ? BorderSide.none : const BorderSide(color: PoolrColors.field),
            ),
            child: InkWell(
              onTap: onPressed,
              borderRadius: radius,
              hoverColor: filled ? PoolrColors.deepBlue : null,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: filled ? 16 : 15, vertical: filled ? 10 : 9),
                child: Text(
                  label,
                  style: PoolrType.strong.copyWith(
                    fontSize: 14,
                    height: 20 / 14,
                    color: filled ? PoolrColors.white : color,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return onPressed == null ? Opacity(opacity: 0.5, child: button) : button;
  }
}

/// Approved extra: a small box to ask the vendor a question.
class _AskDialog extends StatefulWidget {
  const _AskDialog({required this.vendor});

  final String vendor;

  @override
  State<_AskDialog> createState() => _AskDialogState();
}

class _AskDialogState extends State<_AskDialog> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _controller.text.trim();
    return Dialog(
      backgroundColor: PoolrColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(header: true, child: Text('Ask ${widget.vendor} a question', style: AdminText.h2)),
              const SizedBox(height: 12),
              AdminTextArea(controller: _controller, label: 'Your question', hint: 'Your question', height: 100),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _ActionButton(label: 'Cancel', color: PoolrColors.navy, onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: 10),
                  _ActionButton(
                    label: 'Send',
                    filled: true,
                    onPressed: text.isEmpty ? null : () => Navigator.pop(context, text),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
