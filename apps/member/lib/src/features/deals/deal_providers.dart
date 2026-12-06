import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import '../../providers.dart';

final dealListingProvider = FutureProvider.autoDispose.family<DealListing, String>(
  (ref, dealId) => ref.watch(dealsRepositoryProvider).listing(dealId),
);

final vendorProvider = FutureProvider.autoDispose.family<Vendor, String>(
  (ref, vendorId) => ref.watch(vendorRepositoryProvider).vendor(vendorId),
);

final reportProvider = FutureProvider.autoDispose.family<InspectionReport?, String>(
  (ref, vendorId) => ref.watch(vendorRepositoryProvider).latestReport(vendorId),
);

final featuredDealProvider = FutureProvider.autoDispose.family<String?, String>(
  (ref, vendorId) => ref.watch(vendorRepositoryProvider).featuredDealId(vendorId),
);
