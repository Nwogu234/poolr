import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'pool_providers.dart';

enum _Filter { all, questions, pinned }

/// Board 9f. The pool's comment threads. Comment text is plain text only.
class CommentsScreen extends ConsumerWidget {
  const CommentsScreen({super.key, required this.poolId});

  final String poolId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<MyPool>(
      value: ref.watch(myPoolProvider(poolId)),
      builder: (p) => _CommentsBody(myPool: p),
    );
  }
}

class _CommentsBody extends ConsumerStatefulWidget {
  const _CommentsBody({required this.myPool});

  final MyPool myPool;

  @override
  ConsumerState<_CommentsBody> createState() => _CommentsBodyState();
}

class _CommentsBodyState extends ConsumerState<_CommentsBody> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  var _filter = _Filter.all;
  var _question = false;
  PoolComment? _replyTo;
  String? _error;
  var _sending = false;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  String get _poolId => widget.myPool.pool.id;

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    final l10n = context.l10n;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(commentsRepositoryProvider)
          .post(_poolId, body, parentId: _replyTo?.parentId ?? _replyTo?.id, isQuestion: _question && _replyTo == null);
      _text.clear();
      setState(() {
        _replyTo = null;
        _question = false;
      });
    } on CommentException catch (e) {
      setState(
        () => _error = switch (e.code) {
          CommentException.hasPaymentDetails => l10n.commentHasPaymentDetails,
          CommentException.rateLimited => l10n.commentRateLimited,
          _ => l10n.somethingWentWrong,
        },
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final vendor = widget.myPool.pool.deal.vendor.name;
    final thread = ref.watch(poolCommentsProvider(_poolId)).value;
    final all = (thread?.comments ?? const <PoolComment>[]).where((c) => !c.deleted).toList();
    final now = ref.watch(clockProvider)();
    // A business that has left keeps the thread as history, with no composer.
    final readOnly = widget.myPool.seatStatus == SeatStatus.ended;
    final me = ref.watch(currentUserProvider).value?.fullName;
    final myInitials = me
        ?.split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    // Threads: each top-level comment followed by its replies, oldest first.
    final tops = all.where((c) => c.parentId == null).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final shown = tops.where(
      (c) => switch (_filter) {
        _Filter.all => true,
        _Filter.questions => c.isQuestion,
        _Filter.pinned => c.pinned,
      },
    );

    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Row(
                children: [
                  PoolrIconButton(
                    icon: LucideIcons.chevronLeft,
                    tooltip: l10n.back,
                    muted: true,
                    onPressed: () => context.canPop() ? context.pop() : context.go(Routes.pool(_poolId)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(l10n.commentsHeader(vendor), style: PoolrType.strong.copyWith(fontSize: 14)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (f, label) in [
                          (_Filter.all, l10n.filterAll),
                          (_Filter.questions, l10n.filterQuestions(vendor)),
                          (_Filter.pinned, l10n.filterPinned),
                        ]) ...[
                          _FilterChip(label: label, on: _filter == f, onTap: () => setState(() => _filter = f)),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: PoolrColors.line),
                    ),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          const WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: Icon(LucideIcons.pin, size: 14, color: PoolrColors.blue),
                            ),
                          ),
                          TextSpan(
                            text: l10n.pinnedLead,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: l10n.pinnedBody(vendor)),
                        ],
                      ),
                      style: PoolrType.caption.copyWith(color: PoolrColors.navy, height: 1.45),
                    ),
                  ),
                  for (final top in shown) ...[
                    _CommentTile(
                      comment: top,
                      vendor: vendor,
                      now: now,
                      myInitials: myInitials,
                      onReply: readOnly ? null : () => _startReply(top),
                      onLike: readOnly ? null : () => _like(top),
                    ),
                    for (final r
                        in all.where((c) => c.parentId == top.id).toList()
                          ..sort((a, b) => a.createdAt.compareTo(b.createdAt)))
                      _CommentTile(
                        comment: r,
                        vendor: vendor,
                        now: now,
                        indent: true,
                        myInitials: myInitials,
                        onReply: readOnly ? null : () => _startReply(r),
                        onLike: readOnly ? null : () => _like(r),
                      ),
                    if (top.isWaitingForVendor)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(44, 6, 0, 0),
                        child: Text(
                          l10n.waitingForVendor(vendor, _within(context, thread?.vendorReplyHours)),
                          style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.amber),
                        ),
                      ),
                  ],
                  const SizedBox(height: 14),
                  Text(l10n.commentsFooter, textAlign: TextAlign.center, style: PoolrType.small),
                ],
              ),
            ),
            if (!readOnly)
              _Composer(
                controller: _text,
                focus: _focus,
                vendor: vendor,
                question: _question,
                replyTo: _replyTo,
                error: _error,
                sending: _sending,
                onToggleQuestion: () => setState(() => _question = !_question),
                onCancelReply: () => setState(() => _replyTo = null),
                onSend: _send,
              ),
          ],
        ),
      ),
    );
  }

  void _startReply(PoolComment c) {
    setState(() => _replyTo = c);
    _focus.requestFocus();
  }

  void _like(PoolComment c) => ref.read(commentsRepositoryProvider).setLiked(_poolId, c.id, liked: !c.likedByMe);

  String _within(BuildContext context, int? hours) {
    final l10n = context.l10n;
    if (hours == null || hours == 24) return l10n.withinADay;
    if (hours < 24) return l10n.withinHours(hours);
    return l10n.withinDays((hours / 24).ceil());
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PoolrRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: on ? PoolrColors.navy : null,
            borderRadius: BorderRadius.circular(PoolrRadius.pill),
            border: on ? null : Border.all(color: PoolrColors.field),
          ),
          child: Text(
            label,
            style: PoolrType.caption.copyWith(
              color: on ? PoolrColors.white : PoolrColors.navy,
              fontWeight: on ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({
    required this.comment,
    required this.vendor,
    required this.now,
    required this.onReply,
    required this.onLike,
    this.myInitials,
    this.indent = false,
  });

  final PoolComment comment;
  final String vendor;
  final DateTime now;

  /// Null when the thread is read-only (the business has left the pool).
  final VoidCallback? onReply;
  final VoidCallback? onLike;
  final String? myInitials;
  final bool indent;

  String _initials() {
    final c = comment;
    if (c.isMine && myInitials != null) return myInitials!;
    if (c.isVendor || c.isPoolr) return c.authorFirstName.characters.first.toUpperCase();
    final words = (c.authorBusinessName ?? c.authorFirstName)
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && w != 'Ltd' && w != '&')
        .toList();
    return words.take(2).map((w) => w[0].toUpperCase()).join();
  }

  String _ago(BuildContext context) {
    final l10n = context.l10n;
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(comment.createdAt.year, comment.createdAt.month, comment.createdAt.day);
    final days = today.difference(day).inDays;
    if (days <= 0) return l10n.hoursAgo(now.difference(comment.createdAt).inHours);
    if (days == 1) return l10n.timeYesterday;
    return l10n.timeDaysAgo(days);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = comment;
    final (avatarBg, avatarFg) = c.isVendor
        ? (PoolrColors.blue, PoolrColors.white)
        : c.isMine
        ? (PoolrColors.lightBlue, PoolrColors.blue)
        : (PoolrColors.greenTint, PoolrColors.green);
    final badge = c.isVendor
        ? (l10n.badgeVendor, PoolrColors.blue, PoolrColors.white)
        : switch (c.authorStanding) {
            Standing.trusted => (l10n.badgeTrusted, PoolrColors.lightBlue, PoolrColors.blue),
            Standing.longStanding => (l10n.badgeLongStanding, PoolrColors.lightBlue, PoolrColors.blue),
            _ => null,
          };
    return Padding(
      padding: EdgeInsets.only(top: 14, left: indent ? 44 : 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InitialsAvatar(initials: _initials(), background: avatarBg, foreground: avatarFg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: c.authorLabel,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (badge != null) ...[
                        const TextSpan(text: ' '),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                            decoration: BoxDecoration(color: badge.$2, borderRadius: BorderRadius.circular(99)),
                            child: Text(badge.$1, style: PoolrType.strong.copyWith(fontSize: 11, color: badge.$3)),
                          ),
                        ),
                      ],
                      TextSpan(
                        text: ' · ${_ago(context)}',
                        style: const TextStyle(color: PoolrColors.slate),
                      ),
                    ],
                  ),
                  style: PoolrType.caption.copyWith(color: PoolrColors.navy),
                ),
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: c.isVendor ? PoolrColors.lightBlue : PoolrColors.mist,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(4),
                      topRight: Radius.circular(14),
                      bottomLeft: Radius.circular(14),
                      bottomRight: Radius.circular(14),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (c.isQuestion)
                        Text(
                          l10n.questionFor(vendor.toUpperCase()),
                          style: PoolrType.strong.copyWith(fontSize: 11, color: PoolrColors.blue),
                        ),
                      // Plain text only: never parsed as HTML or links.
                      Text(c.body, style: PoolrType.bodySm.copyWith(height: 1.45)),
                    ],
                  ),
                ),
                if (onReply != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      InkWell(
                        onTap: onReply,
                        child: Text(
                          l10n.replyLabel,
                          style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.blue),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Semantics(
                        button: true,
                        label: l10n.likeCount(c.likes),
                        excludeSemantics: true,
                        child: InkWell(
                          onTap: onLike,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.thumbsUp,
                                size: 13,
                                color: c.likedByMe ? PoolrColors.blue : PoolrColors.slate,
                              ),
                              if (c.likes > 0) ...[
                                const SizedBox(width: 4),
                                Text(
                                  '${c.likes}',
                                  style: PoolrType.small.copyWith(
                                    color: c.likedByMe ? PoolrColors.blue : PoolrColors.slate,
                                    fontWeight: c.likedByMe ? FontWeight.w700 : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focus,
    required this.vendor,
    required this.question,
    required this.replyTo,
    required this.error,
    required this.sending,
    required this.onToggleQuestion,
    required this.onCancelReply,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final String vendor;
  final bool question;
  final PoolComment? replyTo;
  final String? error;
  final bool sending;
  final VoidCallback onToggleQuestion;
  final VoidCallback onCancelReply;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 22 + bottom),
      decoration: const BoxDecoration(
        color: PoolrColors.white,
        border: Border(top: BorderSide(color: PoolrColors.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (replyTo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(child: Text(l10n.replyingTo(replyTo!.authorFirstName), style: PoolrType.small)),
                  PoolrLink(label: l10n.cancelReply, fontSize: 12, onPressed: onCancelReply),
                ],
              ),
            ),
          Container(
            height: 48,
            padding: const EdgeInsets.only(left: 14, right: 6),
            decoration: BoxDecoration(
              border: Border.all(color: error == null ? PoolrColors.field : PoolrColors.red),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focus,
                    style: PoolrType.bodySm,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      hintText: l10n.addAComment,
                      hintStyle: PoolrType.bodySm.copyWith(color: PoolrColors.seatOpen),
                    ),
                  ),
                ),
                if (replyTo == null)
                  Semantics(
                    button: true,
                    toggled: question,
                    child: InkWell(
                      onTap: onToggleQuestion,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: question ? PoolrColors.blue : PoolrColors.mist,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.askVendor(vendor),
                          style: PoolrType.small.copyWith(color: question ? PoolrColors.white : PoolrColors.ink),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Tooltip(
                  message: l10n.sendComment,
                  child: Semantics(
                    button: true,
                    label: l10n.sendComment,
                    excludeSemantics: true,
                    child: Material(
                      color: PoolrColors.blue,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: sending ? null : onSend,
                        child: const SizedBox.square(
                          dimension: 36,
                          child: Icon(LucideIcons.arrowUp, size: 18, color: PoolrColors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Semantics(
                liveRegion: true,
                child: Text(error!, style: PoolrType.small.copyWith(color: PoolrColors.red)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Dates helper kept local to avoid an unused import warning.
// ignore: unused_element
