import 'package:poolr_core/poolr_core.dart';

import 'deals_mapper.dart';

/// `pool_preview(p_share_slug)` -> [PoolPreview]. Signed out the RPC sends
/// members as initials only and no inviter full name (decision C1); the
/// inviter's first name (e.g. "Sam") is sent either way (owner decision,
/// 2026-12-06).
PoolPreview poolPreviewOf(Map<String, Object?> json, {required String shareSlug, String? projectUrl}) {
  final product = _map(json['product']);
  final vendorJson = _map(json['vendor']);
  final inviter = _map(json['inviter']);
  final currency = str(product['currency']) ?? 'GBP';
  final vendorId = str(vendorJson['id']) ?? '';

  final vendor = Vendor(
    id: vendorId,
    name: str(vendorJson['name']) ?? '',
    // CONTRACT GAP: no vendor tagline; the product summary stands in.
    tagline: str(product['summary']) ?? str(product['name']) ?? '',
    grade: gradeOf(vendorJson['grade']),
    score: intOf(vendorJson['score']),
    brandColor: brandColorFor(vendorId),
    logoUrl: vendorLogoUrl(projectUrl, vendorJson['logo_path']),
    about: str(vendorJson['about']),
  );

  final tiers = json['tiers'];
  final view = <String, Object?>{
    'product_id': product['id'],
    'deal_type': product['deal_type'],
    'term': product['term'],
    'term_months': product['term_months'],
    'start_at': json['start_at'],
    'normal_price_minor': product['normal_price_minor'],
    'best_price_minor': json['price_now_minor'],
    'currency': currency,
  };
  final base = dealOf(
    view: view,
    product: product,
    tiers: tiers is List ? [for (final t in tiers) _map(t)] : const [],
    vendor: vendor,
    // CONTRACT GAP: pool_preview's product has no category.
  );
  final maxSeats = intOf(json['max_seats']);
  final deal = maxSeats == null
      ? base
      : Deal(
          id: base.id,
          vendor: base.vendor,
          category: base.category,
          dealType: base.dealType,
          normalPrice: base.normalPrice,
          tierPrices: base.tierPrices,
          term: base.term,
          startAt: base.startAt,
          priceAfter: base.priceAfter,
          maxSeats: maxSeats,
          noticeDays: base.noticeDays,
          included: base.included,
          closesAt: base.closesAt,
          lifetimePromise: base.lifetimePromise,
        );

  final members = json['members'];
  return PoolPreview(
    shareSlug: shareSlug,
    deal: deal,
    poolNumber: intOf(json['pool_number']) ?? 1,
    inviterName: str(inviter['full_name']),
    inviterFirstName: str(inviter['first_name']),
    // CONTRACT GAP: inviter is null when the starter's seat is gone; the
    // page then shows "?" and no business.
    inviterInitials: str(inviter['initials']) ?? '?',
    inviterBusiness: str(inviter['business_name']) ?? '',
    inviterTown: str(inviter['town']),
    memberCount: intOf(json['member_count']) ?? intOf(json['seats_now']) ?? 0,
    memberInitials: members is List ? [for (final m in members) ?str(_map(m)['business_initials'])] : const [],
  );
}

Map<String, Object?> _map(Object? v) => v is Map ? v.cast<String, Object?>() : const {};
