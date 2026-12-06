import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

/// The backend the portal talks to: Supabase when `SUPABASE_URL` and
/// `SUPABASE_PUBLISHABLE_KEY` are set, otherwise the sample backend
/// (see sample_backend.dart). Set in main.dart and in tests.
final poolrApiProvider = Provider<PoolrApi>((ref) => throw StateError('poolrApiProvider was not set in main.dart'));

/// Email-code sign-in and "Confirm it's you".
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => throw StateError('authRepositoryProvider was not set in main.dart'),
);

/// Who is signed in, kept in step with the auth client (sign-in, sign-out,
/// token refresh).
final sessionProvider = NotifierProvider<SessionNotifier, PoolrSession?>(SessionNotifier.new);

class SessionNotifier extends Notifier<PoolrSession?> {
  @override
  PoolrSession? build() {
    final auth = ref.watch(authRepositoryProvider);
    final sub = auth.sessions().listen((s) => state = s);
    ref.onDispose(sub.cancel);
    return auth.current;
  }
}

/// Changes only on sign-in and sign-out, not on token refresh, so vendor
/// data isn't fetched again every hour.
final signedInUserIdProvider = Provider<String?>((ref) => ref.watch(sessionProvider.select((s) => s?.userId)));

/// One vendor the signed-in person belongs to, from `my_vendors()`.
class VendorMembership {
  const VendorMembership({
    required this.vendorId,
    required this.businessName,
    required this.countryCode,
    required this.currency,
    required this.status,
    required this.role,
    this.tradingName,
  });

  factory VendorMembership.fromJson(Map<String, dynamic> j) => VendorMembership(
    vendorId: j['vendor_id'] as String,
    businessName: j['business_name'] as String,
    tradingName: j['trading_name'] as String?,
    countryCode: (j['country_code'] as String?) ?? '',
    currency: (j['currency'] as String?) ?? 'GBP',
    status: (j['status'] as String?) ?? '',
    role: (j['role'] as String?) ?? '',
  );

  final String vendorId;
  final String businessName;
  final String? tradingName;
  final String countryCode;
  final String currency;

  /// Vendor status (e.g. applied, vetting, approved, suspended).
  final String status;

  /// owner, support or finance.
  final String role;
}

/// The vendors the signed-in person belongs to. Empty when signed out or
/// when they belong to none (they see the "not a vendor" page).
final myVendorsProvider = FutureProvider<List<VendorMembership>>((ref) async {
  final userId = ref.watch(signedInUserIdProvider);
  if (userId == null) return const [];
  final rows = await ref.watch(poolrApiProvider).rpc<List<dynamic>>('my_vendors');
  return [for (final r in rows) VendorMembership.fromJson((r as Map).cast<String, dynamic>())];
});

/// The vendor the portal is showing. A person in more than one vendor
/// sees the first one the backend lists (switching is not on the boards).
final currentVendorProvider = Provider<VendorMembership?>((ref) {
  final list = ref.watch(myVendorsProvider).value;
  return (list == null || list.isEmpty) ? null : list.first;
});

/// Where the router should send someone.
enum VendorAccess {
  /// Not signed in: the sign-in page.
  signedOut,

  /// Signed in, looking up their vendor (or that failed: the page offers
  /// "Try again").
  checking,

  /// Signed in but in no vendor team: the "not a vendor" page.
  notVendor,

  /// Signed in and in a vendor team: the portal.
  vendor,
}

final vendorAccessProvider = Provider<VendorAccess>((ref) {
  if (ref.watch(signedInUserIdProvider) == null) return VendorAccess.signedOut;
  final vendors = ref.watch(myVendorsProvider);
  if (vendors.isLoading || vendors.hasError) return VendorAccess.checking;
  return vendors.requireValue.isEmpty ? VendorAccess.notVendor : VendorAccess.vendor;
});
