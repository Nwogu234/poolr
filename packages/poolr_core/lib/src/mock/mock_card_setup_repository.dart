import '../models/card_setup.dart';
import '../repositories/card_setup_repository.dart';
import '../repositories/reauth_required.dart';

/// Mock of `stripe-setup-intent`. Hands out a dummy SetupIntent; there is no
/// card data here, because cards only ever go from Stripe's element to Stripe.
class MockCardSetupRepository implements CardSetupRepository {
  MockCardSetupRepository({this.reauthFirst = false});

  /// When true the first call fails with REAUTH_REQUIRED, like the real
  /// function does when the last email code is too old (C5).
  bool reauthFirst;

  /// Every call made, newest last: (business id, make default).
  final List<(String, bool)> calls = [];

  static const sample = CardSetup(
    clientSecret: 'seti_mock_bright_secret_mock',
    customerId: 'cus_mock_bright',
    ephemeralKey: 'ek_mock_bright',
  );

  @override
  Future<CardSetup> start({required String businessId, required bool makeDefault}) async {
    calls.add((businessId, makeDefault));
    if (reauthFirst) {
      reauthFirst = false;
      throw const ReauthRequiredException();
    }
    return sample;
  }
}
