import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../common/portal_widgets.dart' show money;
import '../../data/backend.dart';
import '../../providers.dart';
import 'pools_repository.dart';

/// Board V4 view models: the vendor's products, their pools, and the pool
/// open on the right, built from `vendor_pools`, `pool_members` and
/// `pool_comments` (see pools_repository.dart). Money is in minor units.

/// One of the vendor's products, shown as a tab above the page title.
class VendorProduct {
  const VendorProduct({required this.id, required this.name, required this.businessCount, this.seatNote});

  final String id;
  final String name;

  /// Businesses in all of this product's pools ("9 pools, 38 businesses").
  final int businessCount;

  /// The product-specific last sentence of the "Seat changes" box.
  final String? seatNote;
}

/// What the Status column says about a pool.
enum PoolStatusKind { questionWaiting, renewing, forming, allGood }

/// One row of the pools table, plus the detail shown when it is open.
class VendorPool {
  const VendorPool({
    required this.id,
    required this.productId,
    required this.number,
    required this.name,
    required this.seatsNow,
    this.seatsMax = 5,
    required this.currentPriceMinor,
    this.currency = 'GBP',
    required this.started,
    required this.status,
    this.renewsInDays,
    this.seatsToStart,
    this.members = const [],
    this.priceDropNote,
    this.comments = const [],
    this.draftReply = '',
  });

  final String id;
  final String productId;

  /// Pool #n for this product.
  final int number;

  /// The pool's name ("Leeds Salons").
  final String name;
  final int seatsNow;
  final int seatsMax;

  /// Price each business pays now; null while the pool is forming.
  final int? currentPriceMinor;
  final String currency;

  /// Month it started ("Sep 2026"), or "Forming".
  final String started;
  final PoolStatusKind status;
  final int? renewsInDays;
  final int? seatsToStart;
  final List<PoolMember> members;

  /// Blue note under the members ("1 more and everyone drops to £30").
  final String? priceDropNote;
  final List<PoolComment> comments;

  /// Text already typed in the reply box when the pool opens.
  final String draftReply;

  String get title => 'Pool $number · $name';
}

/// A business with a seat in the pool, as `pool_members()` returns it.
class PoolMember {
  const PoolMember({
    required this.businessName,
    required this.note,
    this.seatId,
    this.setupWaiting = false,
    this.removable = false,
  });

  final String businessName;

  /// "joined 2 Dec · setup due 11 Dec", "since Sep".
  final String note;
  final String? seatId;

  /// Set-up not yet confirmed by the vendor or the member.
  final bool setupWaiting;

  /// Active or giving notice: Poolr can be asked to remove them.
  final bool removable;
}

/// A comment in the pool's Questions thread (`pool_comments`).
class PoolComment {
  const PoolComment({
    required this.id,
    required this.authorName,
    required this.body,
    required this.age,
    this.asVendor = false,
    this.asPoolr = false,
    this.isQuestion = false,
    this.pinned = false,
  });

  final String id;
  final String authorName;
  final String body;

  /// "9 hrs ago", "just now".
  final String age;
  final bool asVendor;
  final bool asPoolr;
  final bool isQuestion;
  final bool pinned;

  /// Only the vendor's own replies can be pinned, never Poolr notices.
  bool get canPin => asVendor && !asPoolr;
}

/// The open pool's members and thread.
class PoolDetail {
  const PoolDetail({required this.members, required this.comments, this.openQuestionId});

  final List<PoolMember> members;

  /// Oldest first.
  final List<PoolComment> comments;

  /// The question a reply from the box answers.
  final String? openQuestionId;
}

class PoolsData {
  const PoolsData({required this.products, required this.pools, required this.defaultPoolId});

  final List<VendorProduct> products;

  /// In the board's order (pools that need the vendor first).
  final List<VendorPool> pools;

  /// The pool open on the right when no pool is chosen (the first one);
  /// null when the vendor has no pools.
  final String? defaultPoolId;

  VendorPool? pool(String? id) {
    for (final p in pools) {
      if (p.id == id) return p;
    }
    return null;
  }
}

/// A pool counts as "Renewing soon" when its next renewal is this close.
// TODO(contract): `renews_at` is the earliest seat's next billing date; the
// board's "Renewing in 14 days" needs a clear renewal rule from Backend.
const renewingSoonDays = 14;

/// Text already typed in the reply box when a pool opens.
// TODO(contract): drafts are not stored by the backend. Only the sample data's
// Pool 7 has one, as on board V4.
const sampleDraftReplies = {
  'pool-7': "Yes. Send us your Sage export and we'll do the import for you before 11 Dec. No charge.",
};

/// The order the pools were first listed in, for this vendor and visit, so
/// rows don't jump (and the open pool doesn't change) once a question is
/// answered. Filled by [poolsDataProvider].
final _poolOrderProvider = Provider<List<String>>((ref) {
  ref.watch(currentVendorProvider.select((v) => v?.vendorId));
  return [];
});

/// The vendor's products and pools from `vendor_pools`.
final poolsDataProvider = FutureProvider<PoolsData>((ref) async {
  final order = ref.watch(_poolOrderProvider);
  final payload = await ref.watch(vendorPoolsProvider.future);
  final data = poolsDataFrom(payload, ref.watch(clockProvider)());
  if (order.isEmpty) {
    order.addAll(data.pools.map((p) => p.id));
    return data;
  }
  // Pools seen before keep their place; new ones go after them.
  int rank(int i) {
    final at = order.indexOf(data.pools[i].id);
    return at < 0 ? order.length + i : at;
  }

  final indexes = List.generate(data.pools.length, (i) => i)..sort((a, b) => rank(a).compareTo(rank(b)));
  final pools = [for (final i in indexes) data.pools[i]];
  order.addAll(pools.map((p) => p.id).where((id) => !order.contains(id)));
  return PoolsData(products: data.products, pools: pools, defaultPoolId: pools.isEmpty ? null : pools.first.id);
});

/// The open pool's members (`pool_members`) and thread (`pool_comments`).
final poolDetailProvider = FutureProvider.family<PoolDetail, String>((ref, poolId) async {
  final (members, comments, pools) = await (
    ref.watch(poolMembersProvider(poolId).future),
    ref.watch(poolCommentsProvider(poolId).future),
    ref.watch(vendorPoolsProvider.future),
  ).wait;
  return poolDetailFrom(members, comments, pools.pool(poolId), ref.watch(clockProvider)());
});

PoolsData poolsDataFrom(VendorPoolsPayload payload, DateTime now) {
  final pools = [for (final r in payload.pools) vendorPoolFrom(r, payload.product(r.productId), now)];
  // Pools that need the vendor first; otherwise the backend's order.
  final ordered = [
    ...pools.where((p) => p.status == PoolStatusKind.questionWaiting),
    ...pools.where((p) => p.status == PoolStatusKind.renewing),
    ...pools.where((p) => p.status != PoolStatusKind.questionWaiting && p.status != PoolStatusKind.renewing),
  ];
  return PoolsData(
    products: [
      for (final p in payload.products)
        VendorProduct(id: p.id, name: p.name, businessCount: p.businesses, seatNote: _seatNote(payload, p.id)),
    ],
    pools: ordered,
    defaultPoolId: ordered.isEmpty ? null : ordered.first.id,
  );
}

VendorPool vendorPoolFrom(PoolRow r, ProductRow? product, DateTime now) {
  final renewsIn = r.renewsAt == null ? null : _daysBetween(now, r.renewsAt!);
  final status = r.needsReply
      ? PoolStatusKind.questionWaiting
      : r.forming
      ? PoolStatusKind.forming
      : (renewsIn != null && renewsIn <= renewingSoonDays)
      ? PoolStatusKind.renewing
      : PoolStatusKind.allGood;
  final toNext = r.nextTierSeats == null ? 0 : r.nextTierSeats! - r.seatsNow;
  return VendorPool(
    id: r.id,
    productId: r.productId,
    number: r.number,
    name: poolName(r, product),
    seatsNow: r.seatsNow,
    seatsMax: r.maxSeats,
    // A forming pool has no price yet: the table shows a dash.
    currentPriceMinor: r.forming ? null : r.priceNowMinor,
    currency: r.currency,
    started: r.forming || r.startedAt == null ? 'Forming' : DateFormat('MMM y').format(r.startedAt!.toLocal()),
    status: status,
    renewsInDays: renewsIn,
    seatsToStart: r.seatsToStart,
    priceDropNote: !r.forming && toNext > 0 && r.nextTierPriceMinor != null
        ? '$toNext more and everyone drops to ${money(r.nextTierPriceMinor!, currency: r.currency)}'
        : null,
    draftReply: sampleDraftReplies[r.id] ?? '',
  );
}

PoolDetail poolDetailFrom(List<PoolMemberRow> members, PoolCommentsPayload comments, PoolRow? pool, DateTime now) =>
    PoolDetail(
      // Members whose set-up waits on the vendor first, otherwise in joining order.
      members: [
        for (final m in [...members.where((m) => m.setupWaiting), ...members.where((m) => !m.setupWaiting)])
          PoolMember(
            businessName: m.businessName,
            note: memberNote(m, pool, now),
            seatId: m.seatId,
            setupWaiting: m.setupWaiting,
            removable: m.status == 'active' || m.status == 'notice',
          ),
      ],
      comments: [
        for (final c in comments.comments)
          PoolComment(
            id: c.id,
            authorName: c.authorName,
            body: c.body,
            age: timeAgo(c.createdAt, now),
            asVendor: c.isVendor,
            asPoolr: c.isPoolr,
            isQuestion: c.isQuestion,
            pinned: c.pinned,
          ),
      ],
      openQuestionId: comments.openQuestionId,
    );

/// "joined 28 Nov", "joined 2 Dec · setup due 11 Dec", "since Sep",
/// "since Dec 2025 · leaving 4 Jan".
String memberNote(PoolMemberRow m, PoolRow? pool, DateTime now) {
  final day = DateFormat('d MMM');
  if (m.status == 'pledged' || m.startedAt == null) {
    return m.joinedAt == null ? 'joined' : 'joined ${day.format(m.joinedAt!.toLocal())}';
  }
  final String start;
  if (m.setupWaiting) {
    start =
        'joined ${day.format((m.joinedAt ?? m.startedAt!).toLocal())} · setup due ${day.format(m.setupDueAt!.toLocal())}';
  } else {
    final since = m.startedAt!.toLocal();
    start = 'since ${DateFormat(since.year == now.year ? 'MMM' : 'MMM y').format(since)}';
  }
  // TODO(contract): pool_members has no leaves_at; this uses the pool's
  // seat_opening_at, the earliest leaving date.
  if (m.status == 'notice' && pool?.seatOpeningAt != null) {
    return '$start · leaving ${day.format(pool!.seatOpeningAt!.toLocal())}';
  }
  return start;
}

/// "Leeds Salons" from "Pool 7 · Leeds Salons"; the product's name when the
/// label has no town.
// TODO(contract): `label` carries the first business's town ("Pool 7 · Leeds");
// the board names pools ("Leeds Salons").
String poolName(PoolRow r, ProductRow? product) {
  final name = r.label.replaceFirst(RegExp(r'^Pool \d+\s*·?\s*'), '').trim();
  return name.isNotEmpty ? name : (product?.name ?? '');
}

/// "Pool 1 has a seat opening on 4 Jan." for the product's first opening.
String? _seatNote(VendorPoolsPayload payload, String productId) {
  PoolRow? first;
  for (final p in payload.pools) {
    if (p.productId != productId || p.seatOpeningAt == null) continue;
    if (first == null || p.seatOpeningAt!.isBefore(first.seatOpeningAt!)) first = p;
  }
  if (first == null) return null;
  return 'Pool ${first.number} has a seat opening on ${DateFormat('d MMM').format(first.seatOpeningAt!.toLocal())}.';
}

/// Whole calendar days from [now] to [at], in the device's time zone.
int _daysBetween(DateTime now, DateTime at) {
  final a = at.toLocal();
  return DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
}

/// "9 hrs ago", "just now".
String timeAgo(DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return d.inMinutes == 1 ? '1 min ago' : '${d.inMinutes} mins ago';
  if (d.inDays < 1) return d.inHours == 1 ? '1 hr ago' : '${d.inHours} hrs ago';
  return d.inDays == 1 ? '1 day ago' : '${d.inDays} days ago';
}

/// Card numbers (13 to 19 digits, spaces or dashes allowed) and UK sort
/// code + 8-digit account number pairs, in either order. Comments holding
/// them are not sent (the server refuses them too).
final _cardNumber = RegExp(r'(?<!\d)\d(?:[ -]?\d){12,18}(?!\d)');
final _sortThenAccount = RegExp(r'(?<!\d)\d{2}[ -]?\d{2}[ -]?\d{2}(?!\d)\D{0,30}?(?<!\d)\d{8}(?!\d)');
final _accountThenSort = RegExp(r'(?<!\d)\d{8}(?!\d)\D{0,30}?(?<!\d)\d{2}[ -]?\d{2}[ -]?\d{2}(?!\d)');

bool hasPaymentDetails(String text) =>
    _cardNumber.hasMatch(text) || _sortThenAccount.hasMatch(text) || _accountThenSort.hasMatch(text);

/// The page's local state: chosen product tab and filter, "Show all" and
/// unsent drafts. Kept outside the screen so it survives opening another
/// pool (a new address).
class PoolsViewState {
  const PoolsViewState({this.productId, this.filter = PoolFilter.all, this.showAll = false, this.drafts = const {}});

  /// Null until a tab is tapped: then the open pool's product.
  final String? productId;
  final PoolFilter filter;
  final bool showAll;

  /// Unsent reply text, by pool id.
  final Map<String, String> drafts;

  PoolsViewState copyWith({String? productId, PoolFilter? filter, bool? showAll, Map<String, String>? drafts}) =>
      PoolsViewState(
        productId: productId ?? this.productId,
        filter: filter ?? this.filter,
        showAll: showAll ?? this.showAll,
        drafts: drafts ?? this.drafts,
      );
}

enum PoolFilter { all, needReply, forming, renewingSoon }

class PoolsController extends Notifier<PoolsViewState> {
  @override
  PoolsViewState build() => const PoolsViewState();

  void selectProduct(String id) => state = state.copyWith(productId: id, filter: PoolFilter.all, showAll: false);

  void selectFilter(PoolFilter f) => state = state.copyWith(filter: f);

  void showAll() => state = state.copyWith(showAll: true);

  void saveDraft(String poolId, String text) => state = state.copyWith(drafts: {...state.drafts, poolId: text});
}

final poolsControllerProvider = NotifierProvider<PoolsController, PoolsViewState>(PoolsController.new);
