import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Board V4 sample data: Payflow's products, their pools, and the pool
/// detail on the right. Names follow the backend contract where obvious
/// (`pools`, `pool_seats`, `pool_comments`); money is in pence.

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
  const PoolMember({required this.businessName, required this.note});

  final String businessName;

  /// "joined 2 Dec · setup due 11 Dec", "since Sep".
  final String note;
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

  PoolComment copyWith({bool? pinned}) => PoolComment(
    id: id,
    authorName: authorName,
    body: body,
    age: age,
    asVendor: asVendor,
    asPoolr: asPoolr,
    isQuestion: isQuestion,
    pinned: pinned ?? this.pinned,
  );
}

class PoolsData {
  const PoolsData({required this.products, required this.pools, required this.defaultPoolId});

  final List<VendorProduct> products;

  /// In the board's order (pools that need the vendor first).
  final List<VendorPool> pools;

  /// The pool open on the right when no pool is chosen (Pool 7).
  final String defaultPoolId;

  VendorPool? pool(String id) {
    for (final p in pools) {
      if (p.id == id) return p;
    }
    return null;
  }
}

const _sinceSep = 'since Sep';

/// Payflow Ltd's pools from board V4. Pools 2, 3 and 5 (behind "Show all")
/// and the two Payflow Pensions pools are not on the board.
const poolsSample = PoolsData(
  defaultPoolId: 'pool-7',
  products: [
    VendorProduct(
      id: 'payflow-payroll',
      name: 'Payflow Payroll',
      businessCount: 38,
      seatNote: 'Pool 1 has a seat opening on 4 Jan.',
    ),
    VendorProduct(id: 'payflow-pensions', name: 'Payflow Pensions', businessCount: 7),
  ],
  pools: [
    VendorPool(
      id: 'pool-7',
      productId: 'payflow-payroll',
      number: 7,
      name: 'Leeds Salons',
      seatsNow: 4,
      currentPriceMinor: 3400,
      started: 'Sep 2026',
      status: PoolStatusKind.questionWaiting,
      members: [
        PoolMember(businessName: 'Glow Studio', note: 'joined 2 Dec · setup due 11 Dec'),
        PoolMember(businessName: 'Cut & Co', note: _sinceSep),
        PoolMember(businessName: 'Hair by Nia', note: _sinceSep),
        PoolMember(businessName: 'The Barber Room', note: _sinceSep),
      ],
      priceDropNote: '1 more and everyone drops to £30',
      comments: [
        PoolComment(
          id: 'c-7-1',
          authorName: 'Glow Studio',
          body: 'Can we import our old payroll from Sage before the first run?',
          age: '9 hrs ago',
          isQuestion: true,
        ),
      ],
      draftReply: "Yes. Send us your Sage export and we'll do the import for you before 11 Dec. No charge.",
    ),
    VendorPool(
      id: 'pool-1',
      productId: 'payflow-payroll',
      number: 1,
      name: 'Harrogate Vets',
      seatsNow: 5,
      currentPriceMinor: 3000,
      started: 'Dec 2025',
      status: PoolStatusKind.renewing,
      renewsInDays: 14,
      members: [
        PoolMember(businessName: 'Ripon Road Vets', note: 'since Dec 2025'),
        PoolMember(businessName: 'Valley Animal Clinic', note: 'since Dec 2025'),
        PoolMember(businessName: 'Paws & Claws', note: 'since Dec 2025 · leaving 4 Jan'),
        PoolMember(businessName: 'Stray Lane Vets', note: 'since Jan'),
        PoolMember(businessName: 'Knaresborough Pets', note: 'since Mar'),
      ],
    ),
    VendorPool(
      id: 'pool-9',
      productId: 'payflow-payroll',
      number: 9,
      name: 'Bright Dental',
      seatsNow: 2,
      currentPriceMinor: null,
      started: 'Forming',
      status: PoolStatusKind.forming,
      seatsToStart: 1,
      members: [
        PoolMember(businessName: 'Bright Dental', note: 'joined 28 Nov'),
        PoolMember(businessName: 'Smile Leeds', note: 'joined 1 Dec'),
      ],
    ),
    VendorPool(
      id: 'pool-8',
      productId: 'payflow-payroll',
      number: 8,
      name: 'York Cafés',
      seatsNow: 3,
      currentPriceMinor: 3800,
      started: 'Oct 2026',
      status: PoolStatusKind.allGood,
      members: [
        PoolMember(businessName: 'Bean There', note: 'since Oct'),
        PoolMember(businessName: 'The Shambles Café', note: 'since Oct'),
        PoolMember(businessName: 'Minster Coffee', note: 'since Oct'),
      ],
    ),
    VendorPool(
      id: 'pool-4',
      productId: 'payflow-payroll',
      number: 4,
      name: 'Sheffield Builders',
      seatsNow: 5,
      currentPriceMinor: 3000,
      started: 'Jun 2026',
      status: PoolStatusKind.allGood,
      members: [
        PoolMember(businessName: 'Steel City Build', note: 'since Jun'),
        PoolMember(businessName: 'Don Valley Joinery', note: 'since Jun'),
        PoolMember(businessName: 'Hillsborough Roofing', note: 'since Jun'),
        PoolMember(businessName: 'Peak Plastering', note: 'since Jul'),
        PoolMember(businessName: 'Kelham Brickwork', note: 'since Aug'),
      ],
    ),
    VendorPool(
      id: 'pool-6',
      productId: 'payflow-payroll',
      number: 6,
      name: 'Manchester Gyms',
      seatsNow: 1,
      currentPriceMinor: null,
      started: 'Forming',
      status: PoolStatusKind.forming,
      seatsToStart: 2,
      members: [PoolMember(businessName: 'Ancoats Strength', note: 'joined 30 Nov')],
    ),
    VendorPool(
      id: 'pool-2',
      productId: 'payflow-payroll',
      number: 2,
      name: 'Bradford Opticians',
      seatsNow: 5,
      currentPriceMinor: 3000,
      started: 'Feb 2026',
      status: PoolStatusKind.allGood,
      members: [
        PoolMember(businessName: 'Clear Sight', note: 'since Feb'),
        PoolMember(businessName: 'Manningham Eyecare', note: 'since Feb'),
        PoolMember(businessName: 'Focus Opticians', note: 'since Feb'),
        PoolMember(businessName: 'Saltaire Optical', note: 'since Mar'),
        PoolMember(businessName: 'Ilkley Eyes', note: 'since Apr'),
      ],
    ),
    VendorPool(
      id: 'pool-3',
      productId: 'payflow-payroll',
      number: 3,
      name: 'Wakefield Florists',
      seatsNow: 5,
      currentPriceMinor: 3000,
      started: 'Mar 2026',
      status: PoolStatusKind.allGood,
      members: [
        PoolMember(businessName: 'Petal & Stem', note: 'since Mar'),
        PoolMember(businessName: 'The Flower Cart', note: 'since Mar'),
        PoolMember(businessName: 'Bloom Wakefield', note: 'since Mar'),
        PoolMember(businessName: 'Wild Rose Florist', note: 'since Apr'),
        PoolMember(businessName: 'Ossett Flowers', note: 'since May'),
      ],
    ),
    VendorPool(
      id: 'pool-5',
      productId: 'payflow-payroll',
      number: 5,
      name: 'Hull Estate Agents',
      seatsNow: 5,
      currentPriceMinor: 3000,
      started: 'Jul 2026',
      status: PoolStatusKind.allGood,
      members: [
        PoolMember(businessName: 'Humber Homes', note: 'since Jul'),
        PoolMember(businessName: 'Marina Lettings', note: 'since Jul'),
        PoolMember(businessName: 'Old Town Property', note: 'since Jul'),
        PoolMember(businessName: 'Beverley Road Sales', note: 'since Aug'),
        PoolMember(businessName: 'Hessle Estates', note: 'since Sep'),
      ],
    ),
    VendorPool(
      id: 'pool-p1',
      productId: 'payflow-pensions',
      number: 1,
      name: 'Leeds Dentists',
      seatsNow: 5,
      currentPriceMinor: 2200,
      started: 'Mar 2026',
      status: PoolStatusKind.allGood,
      members: [
        PoolMember(businessName: 'Headingley Dental', note: 'since Mar'),
        PoolMember(businessName: 'Roundhay Smiles', note: 'since Mar'),
        PoolMember(businessName: 'Chapel Allerton Dental', note: 'since Mar'),
        PoolMember(businessName: 'Kirkstall Dental Care', note: 'since Apr'),
        PoolMember(businessName: 'Bright Dental', note: 'since May'),
      ],
    ),
    VendorPool(
      id: 'pool-p2',
      productId: 'payflow-pensions',
      number: 2,
      name: 'York Vets',
      seatsNow: 2,
      currentPriceMinor: null,
      started: 'Forming',
      status: PoolStatusKind.forming,
      seatsToStart: 1,
      members: [
        PoolMember(businessName: 'Clifton Moor Vets', note: 'joined 25 Nov'),
        PoolMember(businessName: 'Ouse Valley Vets', note: 'joined 3 Dec'),
      ],
    ),
  ],
);

final poolsDataProvider = Provider<PoolsData>((ref) => poolsSample);

/// Card numbers (13 to 19 digits, spaces or dashes allowed) and UK sort
/// code + 8-digit account number pairs, in either order. Comments holding
/// them are not sent (the server refuses them too).
final _cardNumber = RegExp(r'(?<!\d)\d(?:[ -]?\d){12,18}(?!\d)');
final _sortThenAccount = RegExp(r'(?<!\d)\d{2}[ -]?\d{2}[ -]?\d{2}(?!\d)\D{0,30}?(?<!\d)\d{8}(?!\d)');
final _accountThenSort = RegExp(r'(?<!\d)\d{8}(?!\d)\D{0,30}?(?<!\d)\d{2}[ -]?\d{2}[ -]?\d{2}(?!\d)');

bool hasPaymentDetails(String text) =>
    _cardNumber.hasMatch(text) || _sortThenAccount.hasMatch(text) || _accountThenSort.hasMatch(text);

/// The page's local state: chosen product tab and filter, "Show all", the
/// vendor's replies, pins and drafts. Kept outside the screen so it survives
/// opening another pool (a new address).
class PoolsViewState {
  const PoolsViewState({
    this.productId,
    this.filter = PoolFilter.all,
    this.showAll = false,
    this.posted = const {},
    this.pinned = const {},
    this.drafts = const {},
  });

  /// Null until a tab is tapped: then the open pool's product.
  final String? productId;
  final PoolFilter filter;
  final bool showAll;

  /// The vendor's own replies, by pool id.
  final Map<String, List<PoolComment>> posted;

  /// Ids of pinned comments.
  final Set<String> pinned;

  /// Unsent reply text, by pool id.
  final Map<String, String> drafts;

  PoolsViewState copyWith({
    String? productId,
    PoolFilter? filter,
    bool? showAll,
    Map<String, List<PoolComment>>? posted,
    Set<String>? pinned,
    Map<String, String>? drafts,
  }) => PoolsViewState(
    productId: productId ?? this.productId,
    filter: filter ?? this.filter,
    showAll: showAll ?? this.showAll,
    posted: posted ?? this.posted,
    pinned: pinned ?? this.pinned,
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

  void reply(String poolId, PoolComment comment) => state = state.copyWith(
    posted: {
      ...state.posted,
      poolId: [...?state.posted[poolId], comment],
    },
    drafts: {...state.drafts, poolId: ''},
  );

  void togglePin(String commentId) => state = state.copyWith(
    pinned: state.pinned.contains(commentId) ? ({...state.pinned}..remove(commentId)) : {...state.pinned, commentId},
  );
}

final poolsControllerProvider = NotifierProvider<PoolsController, PoolsViewState>(PoolsController.new);
