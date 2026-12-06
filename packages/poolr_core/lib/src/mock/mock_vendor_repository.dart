import '../models/inspection.dart';
import '../models/vendor.dart';
import '../repositories/vendor_repository.dart';
import 'sample_data.dart';

/// Serves the board vendors and Payflow's report.
class MockVendorRepository implements VendorRepository {
  late final Map<String, Vendor> _vendors = {
    for (final v in [
      SampleData.payflow,
      SampleData.shieldbox,
      SampleData.tidybooks,
      SampleData.clearcall,
      SampleData.ledgerly,
      SampleData.booksy,
    ])
      v.id: v,
  };

  @override
  Future<Vendor> vendor(String vendorId) async => _vendors[vendorId] ?? (throw StateError('No vendor $vendorId'));

  @override
  Future<InspectionReport?> latestReport(String vendorId) async =>
      vendorId == SampleData.payflowReport.vendorId ? SampleData.payflowReport : null;

  @override
  Future<String?> featuredDealId(String vendorId) async => switch (vendorId) {
    'v_payflow' => SampleData.payflowDeal.id,
    'v_shieldbox' => SampleData.shieldboxDeal.id,
    'v_tidybooks' => SampleData.tidybooksDeal.id,
    'v_clearcall' => SampleData.clearcallDeal.id,
    _ => null,
  };
}
