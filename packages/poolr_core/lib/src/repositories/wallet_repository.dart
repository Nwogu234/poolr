import '../models/wallet.dart';

/// Cards and where VAT invoices go.
abstract interface class WalletRepository {
  Future<PaymentCard?> defaultCard();

  Future<String> invoiceEmail();
}
