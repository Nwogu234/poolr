import 'package:poolr_supabase/poolr_supabase.dart';

/// What `vendor-bank-account` answers. Bank name and last 4 only, never
/// the full number.
class SavedBankAccount {
  const SavedBankAccount({this.bankName, this.last4, this.nameMatches, this.payoutsPausedUntil});

  factory SavedBankAccount.fromJson(Map<String, dynamic> j) => SavedBankAccount(
    bankName: j['bank_name'] as String?,
    last4: j['last4'] as String?,
    nameMatches: j['name_matches'] as bool?,
    payoutsPausedUntil: DateTime.tryParse((j['payouts_paused_until'] as String?) ?? ''),
  );

  final String? bankName;
  final String? last4;
  final bool? nameMatches;
  final DateTime? payoutsPausedUntil;
}

/// Sign-up step 2 over [PoolrApi].
class VerifyRepository {
  const VerifyRepository(this._api);

  final PoolrApi _api;

  /// Edge function `vendor-bank-account` (needs a recent sign-in, so call
  /// it through `withReauth`). [bankToken] is the Stripe.js token at sign-up;
  /// it is left out when the bank was changed on Stripe's own payouts page
  /// (Settings), where the server checks [accountNumber] against the account
  /// Stripe pays. [accountNumber] is the 8-digit number for Poolr's own
  /// Confirmation of Payee check. Neither is kept by the app.
  Future<SavedBankAccount> saveBankAccount(String vendorId, {String? bankToken, required String accountNumber}) async {
    final res = await _api.invoke<Map<String, dynamic>>(
      'vendor-bank-account',
      body: {'vendor_id': vendorId, 'bank_token': ?bankToken, 'account_number': accountNumber},
    );
    return SavedBankAccount.fromJson(res);
  }
}
