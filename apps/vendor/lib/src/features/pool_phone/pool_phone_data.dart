import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  PoolComment copyWith({bool? pinned}) => PoolComment(
    id: id,
    author: author,
    authorName: authorName,
    body: body,
    createdAt: createdAt,
    isQuestion: isQuestion,
    pinned: pinned ?? this.pinned,
  );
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
  final List<PoolComment> comments;
}

/// Saved replies the vendor can drop into the box.
class SavedReply {
  const SavedReply({required this.label, required this.body});

  /// Chip label after "Saved reply: ".
  final String label;
  final String body;
}

/// "Saved reply: setup times" (the board does not show its text).
const setupTimesReply = SavedReply(
  label: 'setup times',
  body: 'Setup takes 2 working days once we have your details. We do the first run with you.',
);

/// The reply already typed in the box on board M3.
const draftReply = "Yes. Send us your Sage export and we'll do the import before 11 Dec. No charge.";

/// Pool 7 from board M3. Replaced by `pool_comments()` once the portal is
/// wired to Supabase.
final poolThreadProvider = Provider.family<PoolThread, String>(
  (ref, poolId) => PoolThread(
    id: poolId,
    number: 7,
    name: 'Leeds Salons',
    productName: 'Payflow Payroll',
    seatsNow: 4,
    seatsTarget: 5,
    priceMinor: 3400,
    currency: 'GBP',
    comments: [
      PoolComment(
        id: 'c-1',
        author: CommentAuthor.member,
        authorName: 'Glow Studio',
        body: 'Can we import our old payroll from Sage before the first run?',
        createdAt: DateTime(2026, 12, 5, 10),
        isQuestion: true,
      ),
    ],
  ),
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

/// "9 hrs ago", "just now".
String timeAgo(DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return d.inMinutes == 1 ? '1 min ago' : '${d.inMinutes} mins ago';
  if (d.inDays < 1) return d.inHours == 1 ? '1 hr ago' : '${d.inHours} hrs ago';
  return d.inDays == 1 ? '1 day ago' : '${d.inDays} days ago';
}
