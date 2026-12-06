import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../data/backend.dart';

/// Poolr's bank check (Confirmation of Payee) on the vendor's current bank
/// account, from `vendor_bank_check_status`. Shared by Payouts, Settings
/// and Vetting.
enum BankCheckStatus { noBank, needed, match, closeMatch, noMatch, unavailable }

BankCheckStatus? bankCheckStatusFrom(Object? v) => switch (v) {
  'no_bank' => BankCheckStatus.noBank,
  'needed' => BankCheckStatus.needed,
  'match' => BankCheckStatus.match,
  'close_match' => BankCheckStatus.closeMatch,
  'no_match' => BankCheckStatus.noMatch,
  'unavailable' => BankCheckStatus.unavailable,
  // Anything else is never read as confirmed.
  _ => null,
};

/// The contract's vendor wording for [status]; null when nothing is shown
/// (no bank account yet).
String? bankCheckWording(BankCheckStatus status) => switch (status) {
  BankCheckStatus.noBank => null,
  BankCheckStatus.needed => "Waiting for Poolr's bank check",
  BankCheckStatus.match => 'Bank confirmed',
  BankCheckStatus.closeMatch || BankCheckStatus.noMatch => "The bank name didn't match: please check your details",
  BankCheckStatus.unavailable => "Your bank can't run the check: Poolr will contact you",
};

/// Reads `vendor_bank_check_status(p_vendor_id)`. Only the status is kept:
/// the page already has the bank name and last 4 from its own read.
class BankCheckRepository {
  const BankCheckRepository(this._api);

  final PoolrApi _api;

  /// Null for a status this app doesn't know.
  Future<BankCheckStatus?> status(String vendorId) async {
    final json = await _api.rpc<Object?>('vendor_bank_check_status', params: {'p_vendor_id': vendorId});
    return json is Map ? bankCheckStatusFrom(json['status']) : null;
  }
}

/// The bank check for the vendor the portal is showing. Null for the
/// support role (owner and finance only) and whenever the backend refuses:
/// the line is then hidden.
final bankCheckProvider = FutureProvider<BankCheckStatus?>((ref) async {
  final vendor = ref.watch(currentVendorProvider);
  if (vendor == null || (vendor.role != 'owner' && vendor.role != 'finance')) return null;
  try {
    return await BankCheckRepository(ref.watch(poolrApiProvider)).status(vendor.vendorId);
  } on PoolrRpcException catch (e) {
    if (e.code == 'NOT_ALLOWED') return null;
    rethrow;
  }
});

/// The colour the bank check line is written in: green only for a match.
Color bankCheckColour(BankCheckStatus? status) => switch (status) {
  BankCheckStatus.match => PoolrColors.green,
  BankCheckStatus.closeMatch || BankCheckStatus.noMatch => PoolrColors.red,
  BankCheckStatus.unavailable => PoolrColors.amberInk,
  _ => PoolrColors.slate,
};

/// One line with the bank check wording in [style], or nothing.
class BankCheckLine extends ConsumerWidget {
  const BankCheckLine({super.key, required this.style, this.padding = EdgeInsets.zero});

  final TextStyle style;

  /// Space around the line, only when it is shown.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(bankCheckProvider).value;
    final wording = status == null ? null : bankCheckWording(status);
    if (wording == null) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Text(wording, style: style.copyWith(color: bankCheckColour(status))),
    );
  }
}
