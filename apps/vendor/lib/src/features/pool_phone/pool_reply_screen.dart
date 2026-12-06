import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/portal_widgets.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../pools/pools_repository.dart';
import 'pool_phone_data.dart';

/// Board M3. Reply in a pool: one member question, the reply box, saved
/// replies and Send. The vendor's sent replies join the thread (refetched
/// from `pool_comments` after `vendor_post_comment`) and can be pinned.
class PoolReplyScreen extends ConsumerStatefulWidget {
  const PoolReplyScreen({super.key, required this.poolId});

  final String poolId;

  @override
  ConsumerState<PoolReplyScreen> createState() => _PoolReplyScreenState();
}

class _PoolReplyScreenState extends ConsumerState<PoolReplyScreen> {
  // Starts empty: the backend keeps no drafts.
  final _reply = TextEditingController();
  bool _blocked = false;
  bool _sending = false;

  /// A refused reply or pin, in plain words.
  String? _error;

  @override
  void initState() {
    super.initState();
    _reply.addListener(_onReplyChanged);
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  void _onReplyChanged() {
    // Rebuild for the Send button; drop the warning once the text changes.
    setState(() {
      _blocked = _blocked && hasPaymentDetails(_reply.text);
      _error = null;
    });
  }

  void _insertSavedReply(SavedReply saved) {
    final text = _reply.text;
    final sel = _reply.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final before = text.substring(0, start);
    final pad = before.isEmpty || before.endsWith(' ') || before.endsWith('\n') ? '' : ' ';
    final inserted = '$pad${saved.body}';
    _reply.value = TextEditingValue(
      text: before + inserted + text.substring(end),
      selection: TextSelection.collapsed(offset: start + inserted.length),
    );
  }

  /// The backend's hint when it gives one, otherwise [fallback].
  String _refusal(PoolrRpcException e, String fallback) {
    final hint = e.hint;
    if (hint != null && hint.trim().isNotEmpty) return hint;
    if (e.code == 'NOT_ALLOWED') return 'Only the owner and support team can reply in pools.';
    if (e.code == 'RATE_LIMITED') return 'Too many tries for now. Please wait a little and try again.';
    return fallback;
  }

  Future<void> _send(PoolThread pool) async {
    final body = _reply.text.trim();
    if (body.isEmpty || _sending) return;
    // A first check here; the server refuses these too.
    if (hasPaymentDetails(body)) {
      setState(() => _blocked = true);
      return;
    }
    setState(() => _sending = true);
    try {
      await ref.read(poolsRepositoryProvider).postComment(poolId: pool.id, body: body, parentId: pool.openQuestionId);
      if (!mounted) return;
      _reply.clear();
      ref.invalidate(poolCommentsProvider(pool.id));
      ref.invalidate(vendorPoolsProvider);
    } on PoolrRpcException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.code == 'COMMENT_HAS_PAYMENT_DETAILS') {
          _blocked = true;
        } else {
          _error = _refusal(e, "We couldn't send your reply. Please try again.");
        }
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _togglePin(PoolThread pool, PoolComment c) async {
    if (!c.canPin) return;
    setState(() => _error = null);
    try {
      await ref.read(poolsRepositoryProvider).pinComment(c.id, pinned: !c.pinned);
      ref.invalidate(poolCommentsProvider(pool.id));
    } on PoolrRpcException catch (e) {
      if (mounted) setState(() => _error = _refusal(e, "We couldn't change the pin. Please try again."));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      value: ref.watch(poolThreadProvider(widget.poolId)),
      onRetry: () {
        ref.invalidate(vendorPoolsProvider);
        ref.invalidate(poolCommentsProvider(widget.poolId));
      },
      data: _thread,
    );
  }

  Widget _thread(PoolThread pool) {
    final now = ref.watch(clockProvider)();
    final comments = pool.comments;
    final caption = PoolrType.caption.copyWith(color: PoolrColors.slate);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Row(
                    children: [
                      PoolrIconButton(
                        icon: LucideIcons.chevronLeft,
                        tooltip: 'Back',
                        muted: true,
                        onPressed: () => context.go(Routes.pools),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                'Pool ${pool.number} · ${pool.name}',
                                style: PoolrType.strong.copyWith(fontSize: 16),
                              ),
                            ),
                            Text(
                              '${pool.productName} · ${pool.seatsNow} of ${pool.seatsTarget} · '
                              '${money(pool.priceMinor, currency: pool.currency)}',
                              style: caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < comments.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _CommentBubble(
                          comment: comments[i],
                          ago: timeAgo(comments[i].createdAt, now),
                          onTogglePin: comments[i].canPin ? () => _togglePin(pool, comments[i]) : null,
                        ),
                      ],
                      const SizedBox(height: 11),
                      Text('Everyone in the pool sees your reply.', style: caption),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 130,
                        child: TextField(
                          controller: _reply,
                          expands: true,
                          maxLines: null,
                          minLines: null,
                          textAlignVertical: TextAlignVertical.top,
                          keyboardType: TextInputType.multiline,
                          style: PoolrType.bodyMd.copyWith(height: 1.45),
                          decoration: const InputDecoration(
                            isCollapsed: true,
                            filled: true,
                            fillColor: PoolrColors.white,
                            // Flutter adds the 1.5 border inside; 11 lines the text up with the board.
                            contentPadding: EdgeInsets.fromLTRB(11, 14, 11, 14),
                            border: _boxBorder,
                            enabledBorder: _boxBorder,
                            focusedBorder: _boxBorder,
                            semanticCounterText: '',
                          ),
                        ),
                      ),
                      if (_blocked || _error != null) ...[
                        const SizedBox(height: 8),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _blocked ? "For your safety, comments can't include card or bank details." : _error!,
                            style: PoolrType.caption.copyWith(color: PoolrColors.red, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final saved in ref.watch(savedRepliesProvider))
                            _ReplyChip(label: 'Saved reply: ${saved.label}', onTap: () => _insertSavedReply(saved)),
                          // Dictation is not built yet.
                          const _ReplyChip(label: 'Dictate', icon: LucideIcons.mic, onTap: null),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: PoolrButton(label: 'Send reply', onPressed: _reply.text.trim().isEmpty ? null : () => _send(pool)),
        ),
      ],
    );
  }
}

const _boxBorder = OutlineInputBorder(
  borderRadius: BorderRadius.all(Radius.circular(14)),
  borderSide: BorderSide(color: PoolrColors.blue, width: 1.5),
);

/// A comment in the thread: mist for members and Poolr, light blue for
/// the vendor's own replies, which alone get Pin / Unpin.
class _CommentBubble extends StatelessWidget {
  const _CommentBubble({required this.comment, required this.ago, this.onTogglePin});

  final PoolComment comment;
  final String ago;
  final VoidCallback? onTogglePin;

  @override
  Widget build(BuildContext context) {
    final mine = comment.author == CommentAuthor.vendor;
    final text = PoolrType.bodyMd.copyWith(height: 1.45);
    final meta = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: comment.authorName,
            style: text.copyWith(fontWeight: FontWeight.w700),
          ),
          TextSpan(
            text: comment.pinned ? ' · $ago · Pinned' : ' · $ago',
            style: PoolrType.small.copyWith(height: 1.45),
          ),
        ],
      ),
    );
    return Container(
      padding: EdgeInsets.fromLTRB(14, 14, 14, onTogglePin == null ? 14 : 4),
      decoration: BoxDecoration(
        color: mine ? PoolrColors.lightBlue : PoolrColors.mist,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          meta,
          // User-written: plain text only.
          Text(comment.body, style: text),
          if (onTogglePin != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                button: true,
                label: comment.pinned ? 'Unpin your reply' : 'Pin your reply',
                excludeSemantics: true,
                child: InkWell(
                  onTap: onTogglePin,
                  borderRadius: BorderRadius.circular(8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(comment.pinned ? LucideIcons.pinOff : LucideIcons.pin, size: 14, color: PoolrColors.blue),
                        const SizedBox(width: 4),
                        Text(
                          comment.pinned ? 'Unpin' : 'Pin',
                          style: PoolrType.caption.copyWith(color: PoolrColors.blue, fontWeight: FontWeight.w700),
                        ),
                      ],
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

/// The 40-high outlined chips under the box, inside a 44-high tap area.
class _ReplyChip extends StatelessWidget {
  const _ReplyChip({required this.label, required this.onTap, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = PoolrType.bodySm.copyWith(fontSize: 13);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Material(
            color: PoolrColors.white,
            shape: const StadiumBorder(side: BorderSide(color: PoolrColors.field)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                height: 40,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[Icon(icon, size: 14, color: PoolrColors.navy), const SizedBox(width: 6)],
                      Text(label, style: style),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
