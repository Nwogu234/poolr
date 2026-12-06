import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart' hide ResourceKind;
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/admin_api.dart';
import '../../data/admin_errors.dart';
import '../../providers.dart';
import '../../widgets/admin_ui.dart';
import 'resources_data.dart';

/// A6. Resources feed: posts waiting for a person to check them.
class ResourcesScreen extends ConsumerWidget {
  const ResourcesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final country = ref.watch(countryFilterProvider);
    final postsAsync = ref.watch(resourcePostsProvider);
    final statsAsync = ref.watch(resourcesStatsProvider);

    const header = AdminPageHeader(
      kicker: 'Resources feed',
      title: 'Posts to check',
      subtitle:
          "Members' Resources feed: freebies, new vendors, guides and events. Sponsored posts come only from "
          'vetted vendors and are always labelled.',
    );

    final allPosts = postsAsync.value;
    final stats = statsAsync.value;
    if (allPosts == null || stats == null) {
      final failed = postsAsync.hasError || statsAsync.hasError;
      return AdminPage(
        children: [
          header,
          const SizedBox(height: 20),
          if (failed)
            _LoadError(
              onRetry: () {
                ref.invalidate(resourcePostsProvider);
                ref.invalidate(resourcesStatsProvider);
              },
            )
          else
            Text('Loading posts…', style: AdminText.k),
        ],
      );
    }

    final posts = allPosts.where((p) => country == null || p.country == null || p.country == country.code).toList();
    final money = ref.watch(moneyFormatProvider);
    final revenue = stats.sponsoredRevenueMinor;

    return AdminPage(
      children: [
        header,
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
                      // The contract returns null until the backend counts it.
                      value: revenue == null ? '–' : money.format(Money(revenue, country?.currency ?? 'GBP')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Figure(label: 'Posts published', value: '${stats.postsPublished}'),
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

/// A plain error line with a "Try again" link.
class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(child: Text("Couldn't load the posts.", style: AdminText.k)),
      const SizedBox(width: 8),
      AdminLink('Try again', onPressed: onRetry),
    ],
  );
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

    Future<void> moderate(ModerationAction action) => _review(context, ref, action);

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
          if (p.aiCheckText != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(10)),
              child: Text(p.aiCheckText!, style: AdminText.body.copyWith(fontSize: 13)),
            ),
          ],
          // 12 on the board; the buttons carry 2 of tap area above them.
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: [
              _ActionButton(label: 'Publish', filled: true, onPressed: () => moderate(ModerationAction.publish)),
              if (p.vendorName != null)
                _ActionButton(
                  label: 'Ask a question',
                  color: PoolrColors.blue,
                  onPressed: () => moderate(ModerationAction.question),
                ),
              _ActionButton(
                label: 'Reject',
                color: PoolrColors.red,
                onPressed: () => moderate(ModerationAction.reject),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Asks for the note the contract needs (question, reject), calls
  /// `review_resource_post`, then refreshes the queue and the figures.
  Future<void> _review(BuildContext context, WidgetRef ref, ModerationAction action) async {
    String? note;
    if (action.needsNote) {
      final vendor = post.vendorName ?? post.authorName;
      note = await showDialog<String>(
        context: context,
        builder: (_) => action == ModerationAction.question
            ? _NoteDialog(title: 'Ask $vendor a question', label: 'Your question', action: 'Send')
            : const _NoteDialog(
                title: 'Reject this post?',
                label: 'Reason for rejecting',
                action: 'Reject',
                actionColor: PoolrColors.red,
              ),
      );
      if (note == null || !context.mounted) return;
    }
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      await ref.read(resourcesRepositoryProvider).review(post.id, action, note: note);
      message = switch (action) {
        ModerationAction.publish => 'Published',
        ModerationAction.question => 'Question sent to ${post.vendorName ?? post.authorName}',
        ModerationAction.reject => 'Rejected',
      };
      ref
        ..invalidate(resourcePostsProvider)
        ..invalidate(resourcesStatsProvider);
    } on AdminApiException catch (e) {
      message = adminErrorMessage(e);
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Board button: 10x16 padding, 10 radius, bold 14. Drawn 40 high with a
/// 44-high tap area around it.
class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onPressed, this.filled = false, this.color, this.fill});

  final String label;

  /// null draws the button faded and disabled.
  final VoidCallback? onPressed;
  final bool filled;
  final Color? color;

  /// Fill of a filled button; null = blue.
  final Color? fill;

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
            color: filled ? fill ?? PoolrColors.blue : PoolrColors.white,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: filled ? BorderSide.none : const BorderSide(color: PoolrColors.field),
            ),
            child: InkWell(
              onTap: onPressed,
              borderRadius: radius,
              hoverColor: filled && fill == null ? PoolrColors.deepBlue : null,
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

/// Approved extra: a small box for the note the contract needs, to ask the
/// vendor a question or give the reason for rejecting.
class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.title, required this.label, required this.action, this.actionColor});

  final String title;
  final String label;
  final String action;

  /// Fill of the action button; null = blue.
  final Color? actionColor;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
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
              Semantics(header: true, child: Text(widget.title, style: AdminText.h2)),
              const SizedBox(height: 12),
              AdminTextArea(controller: _controller, label: widget.label, hint: widget.label, height: 100),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _ActionButton(label: 'Cancel', color: PoolrColors.navy, onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: 10),
                  _ActionButton(
                    label: widget.action,
                    filled: true,
                    fill: widget.actionColor,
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
