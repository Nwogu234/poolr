import 'package:poolr_core/poolr_core.dart';

/// Builds the "Pool n is full" offer from a deal listing.
///
/// CONTRACT GAP: there is no `full_pool {number, seats, price_minor}` on
/// `deals_v` (or a `next_pool` RPC), and full pools stay `live`, which only
/// their members can read. Until it lands: when the forming pool is not the
/// deal's first, the pool before it is taken as the full one, at max seats,
/// paying the best (full-pool) tier price. Null when the forming pool is
/// Pool 1 (no earlier pool to be full).
NextPoolOffer? nextPoolOfferOf(DealListing listing, {bool waiting = false}) {
  final open = listing.openPool;
  final fullNumber = listing.fullPoolNumber ?? (open.number > 1 ? open.number - 1 : null);
  if (fullNumber == null) return null;
  final deal = listing.deal;
  return NextPoolOffer(
    deal: deal,
    full: FullPool(number: fullNumber, seats: deal.maxSeats, price: deal.bestPrice),
    openPool: open,
    waiting: waiting,
  );
}
