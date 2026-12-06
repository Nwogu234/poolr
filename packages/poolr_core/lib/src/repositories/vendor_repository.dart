import '../models/inspection.dart';
import '../models/vendor.dart';

/// Vendor profiles and published inspection reports.
abstract interface class VendorRepository {
  Future<Vendor> vendor(String vendorId);

  /// The latest published report, or null before the first inspection.
  Future<InspectionReport?> latestReport(String vendorId);

  /// The deal to open from the profile ("See Clearcall's pool").
  Future<String?> featuredDealId(String vendorId);
}
