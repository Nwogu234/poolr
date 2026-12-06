import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../l10n.dart';
import '../../routes.dart';
import 'feedback_providers.dart';

/// Feedback on a pool's vendor: three 1-5 ratings, an optional comment and
/// the "show my comment" switch (on by default). No board yet: the smallest
/// plain version.
class FeedbackScreen extends ConsumerWidget {
  const FeedbackScreen({super.key, required this.poolId});

  final String poolId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<(MyPool, VendorFeedback?)>(
      value: ref.watch(feedbackFormProvider(poolId)),
      builder: (v) => _FeedbackBody(myPool: v.$1, saved: v.$2),
    );
  }
}

/// Rating keys sent in `p_ratings`.
const _keys = ['delivery', 'value', 'support'];

class _FeedbackBody extends ConsumerStatefulWidget {
  const _FeedbackBody({required this.myPool, required this.saved});

  final MyPool myPool;
  final VendorFeedback? saved;

  @override
  ConsumerState<_FeedbackBody> createState() => _FeedbackBodyState();
}

class _FeedbackBodyState extends ConsumerState<_FeedbackBody> {
  late final Map<String, int> _ratings = {...?widget.saved?.ratings};
  late final _comment = TextEditingController(text: widget.saved?.comment ?? '');
  late bool _visible = widget.saved?.visibleToVendor ?? true;
  bool _busy = false;
  String? _error;

  bool get _canSend => !_busy && _keys.every(_ratings.containsKey);

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final text = _comment.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(feedbackRepositoryProvider)
          .save(
            feedback: VendorFeedback(
              seatId: widget.myPool.seatId,
              ratings: {for (final k in _keys) k: _ratings[k]!},
              comment: text.isEmpty ? null : text,
              visibleToVendor: _visible,
            ),
            previous: widget.saved,
          );
      ref.invalidate(feedbackFormProvider(widget.myPool.pool.id));
      messenger.showSnackBar(SnackBar(content: Text(l10n.feedbackSaved)));
      router.canPop() ? router.pop() : router.go(Routes.pool(widget.myPool.pool.id));
    } on FeedbackException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.code == FeedbackException.hasPaymentDetails ? l10n.commentHasPaymentDetails : l10n.feedbackNotSaved;
      });
    } on Exception {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = l10n.feedbackNotSaved;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final vendor = widget.myPool.pool.deal.vendor.name;
    final labels = {'delivery': l10n.feedbackDelivery, 'value': l10n.feedbackValue, 'support': l10n.feedbackSupport};

    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              title: l10n.feedbackTitle(vendor),
              titleStyle: PoolrType.heading,
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.pool(widget.myPool.pool.id)),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                children: [
                  Text(
                    l10n.feedbackIntro(vendor),
                    style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.4),
                  ),
                  for (final k in _keys)
                    _RatingRow(
                      label: labels[k]!,
                      value: _ratings[k],
                      onChanged: (n) => setState(() => _ratings[k] = n),
                    ),
                  const SizedBox(height: 22),
                  Text(l10n.feedbackCommentLabel, style: PoolrType.strong.copyWith(fontSize: 15)),
                  const SizedBox(height: 8),
                  _CommentBox(controller: _comment, label: l10n.feedbackCommentLabel),
                  const SizedBox(height: 14),
                  _SwitchRow(
                    title: l10n.feedbackShowToVendor(vendor),
                    subtitle: l10n.feedbackShowToVendorNote,
                    value: _visible,
                    onChanged: (v) => setState(() => _visible = v),
                  ),
                ],
              ),
            ),
            BottomActionBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_error case final error?) ...[
                    Text(
                      error,
                      textAlign: TextAlign.center,
                      style: PoolrType.bodySm.copyWith(color: PoolrColors.red),
                    ),
                    const SizedBox(height: 8),
                  ],
                  PoolrButton(
                    label: widget.saved == null ? l10n.feedbackSend : l10n.feedbackSaveChanges,
                    onPressed: _canSend ? _send : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A label and five tappable circles, 1 to 5.
class _RatingRow extends StatelessWidget {
  const _RatingRow({required this.label, required this.value, required this.onChanged});

  final String label;
  final int? value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(label, style: PoolrType.strong.copyWith(fontSize: 15))),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var n = 1; n <= 5; n++) ...[
                if (n > 1) const SizedBox(width: 10),
                _Dot(
                  n: n,
                  filled: value != null && n <= value!,
                  selected: value == n,
                  semanticLabel: l10n.feedbackRatingLabel(n),
                  onTap: () => onChanged(n),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({
    required this.n,
    required this.filled,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
  });

  final int n;
  final bool filled;
  final bool selected;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: filled ? PoolrColors.blue : PoolrColors.white,
        shape: CircleBorder(side: BorderSide(color: filled ? PoolrColors.blue : PoolrColors.field, width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Text(
                '$n',
                style: PoolrType.strong.copyWith(fontSize: 15, color: filled ? PoolrColors.white : PoolrColors.blue),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CommentBox extends StatelessWidget {
  const _CommentBox({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PoolrColors.field),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Semantics(
          label: label,
          child: TextField(
            controller: controller,
            minLines: 1,
            maxLines: null,
            maxLength: 2000,
            keyboardType: TextInputType.multiline,
            style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.45),
            decoration: const InputDecoration(
              isCollapsed: true,
              filled: false,
              counterText: '',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
              semanticCounterText: '',
            ),
          ),
        ),
      ),
    );
  }
}

/// A whole-row switch, as on Notifications (tapping anywhere flips it).
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, required this.subtitle, required this.value, required this.onChanged});

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Material(
      color: PoolrColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: PoolrColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: PoolrType.bodyMd),
                    const SizedBox(height: 2),
                    Text(subtitle, style: PoolrType.small),
                  ],
                ),
              ),
              const SizedBox(width: PoolrSpace.md),
              PoolrSwitch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    ),
  );
}
