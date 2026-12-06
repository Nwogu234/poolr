import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../pools/pools_data.dart' show poolName;
import '../pools/pools_repository.dart';

export '../pools/pools_data.dart' show timeAgo;

/// Who wrote a comment in a pool's thread (`pool_comments.as_vendor` /
/// `as_poolr`; otherwise a member business).
enum CommentAuthor { member, vendor, poolr }

/// One comment in a pool's thread, as the `pool_comments()` RPC returns it.
class PoolComment {
  const PoolComment({
    required this.id,
    required this.author,
    required this.authorName,
    required this.body,
    required this.createdAt,
    this.isQuestion = false,
    this.pinned = false,
  });

  final String id;
  final CommentAuthor author;

  /// Business name shown in bold ("Glow Studio").
  final String authorName;

  /// Written by a user: always shown as plain text.
  final String body;
  final DateTime createdAt;
  final bool isQuestion;
  final bool pinned;

  /// Only the vendor's own replies can be pinned, never members' questions
  /// or Poolr notices.
  bool get canPin => author == CommentAuthor.vendor;
}

/// One pool on the vendor's phone (board M3).
class PoolThread {
  const PoolThread({
    required this.id,
    required this.number,
    required this.name,
    required this.productName,
    required this.seatsNow,
    required this.seatsTarget,
    required this.priceMinor,
    required this.currency,
    required this.comments,
    this.openQuestionId,
  });

  final String id;
  final int number;

  /// "Leeds Salons".
  final String name;

  /// "Payflow Payroll".
  final String productName;
  final int seatsNow;
  final int seatsTarget;

  /// Price per seat now, in pence (£34).
  final int priceMinor;
  final String currency;

  /// Oldest first.
  final List<PoolComment> comments;

  /// The question a reply answers (the one waiting longest).
  final String? openQuestionId;
}

/// Saved replies the vendor can drop into the box.
class SavedReply {
  const SavedReply({required this.label, required this.body});

  /// Chip label after "Saved reply: ".
  final String label;
  final String body;
}

/// "Saved reply: setup times" (the board does not show its text).
// TODO(contract): saved replies have no source in the contract yet.
const setupTimesReply = SavedReply(
  label: 'setup times',
  body: 'Setup takes 2 working days once we have your details. We do the first run with you.',
);

/// The reply already typed in the box on board M3.
// TODO(contract): drafts are not stored by the backend; this is the board's text.
const draftReply = "Yes. Send us your Sage export and we'll do the import before 11 Dec. No charge.";

/// One pool on the phone: its row from `vendor_pools` and its thread from
/// `pool_comments`, through the Pools repository.
final poolThreadProvider = FutureProvider.family<PoolThread, String>((ref, poolId) async {
  final (pools, comments) = await (
    ref.watch(vendorPoolsProvider.future),
    ref.watch(poolCommentsProvider(poolId).future),
  ).wait;
  final pool = pools.pool(poolId);
  if (pool == null) throw const PoolrRpcException('NOT_FOUND');
  return poolThreadFrom(pool, pools.product(pool.productId), comments);
});

PoolThread poolThreadFrom(PoolRow pool, ProductRow? product, PoolCommentsPayload comments) => PoolThread(
  id: pool.id,
  number: pool.number,
  name: poolName(pool, product),
  productName: product?.name ?? '',
  seatsNow: pool.seatsNow,
  seatsTarget: pool.maxSeats,
  priceMinor: pool.priceNowMinor ?? 0,
  currency: pool.currency,
  comments: [
    for (final c in comments.comments)
      PoolComment(
        id: c.id,
        author: c.isPoolr
            ? CommentAuthor.poolr
            : c.isVendor
            ? CommentAuthor.vendor
            : CommentAuthor.member,
        authorName: c.authorName,
        body: c.body,
        createdAt: c.createdAt,
        isQuestion: c.isQuestion,
        pinned: c.pinned,
      ),
  ],
  openQuestionId: comments.openQuestionId,
);

/// 13 to 19 digits, spaces or dashes allowed between them (a card number).
final _cardLike = RegExp(r'(?<!\d)\d(?:[ -]?\d){12,18}(?!\d)');

/// A UK sort code (12-34-56, 12 34 56 or 123456).
final _sortCode = RegExp(r'(?<!\d)\d{2}[ -]?\d{2}[ -]?\d{2}(?!\d)');

/// An 8-digit account number.
final _accountNumber = RegExp(r'(?<!\d)\d{8}(?!\d)');

/// True when [text] holds a card-like number, or a sort code together with
/// an 8-digit account number. Such replies are not sent.
bool hasPaymentDetails(String text) {
  if (_cardLike.hasMatch(text)) return true;
  if (!_accountNumber.hasMatch(text)) return false;
  // The sort code must be separate from the account number.
  final withoutAccounts = text.replaceAll(_accountNumber, ' ');
  return _sortCode.hasMatch(withoutAccounts);
}
