import '../models/account_summary.dart';
import '../models/money.dart';
import '../models/pool.dart';
import '../repositories/account_summary_repository.dart';

/// Aisha at Bright Dental, as on board 12.
class MockAccountSummaryRepository implements AccountSummaryRepository {
  MockAccountSummaryRepository({AccountSummary? value}) : value = value ?? aishaSummary;

  final AccountSummary value;

  static final aishaSummary = AccountSummary(
    role: MemberRole.owner,
    businessVerified: true,
    standing: Standing.trusted,
    paymentsOnTime: 14,
    paymentsDue: 14,
    nextPayment: const Money.whole(24, 'GBP'),
    nextPaymentAt: DateTime(2026, 12, 12),
    openDisputes: 1,
    teamSize: 3,
    passkeyOnThisDevice: true,
  );

  @override
  Future<AccountSummary> summary() async => value;
}
