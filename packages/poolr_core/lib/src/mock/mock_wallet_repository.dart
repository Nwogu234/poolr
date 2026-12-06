import '../models/wallet.dart';
import '../repositories/wallet_repository.dart';
import 'sample_data.dart';

class MockWalletRepository implements WalletRepository {
  @override
  Future<PaymentCard?> defaultCard() async => SampleData.businessCard;

  @override
  Future<String> invoiceEmail() async => SampleData.invoiceEmail;
}
