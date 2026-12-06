import '../models/account_summary.dart';

/// The numbers behind the Account hub rows (board 12).
abstract interface class AccountSummaryRepository {
  Future<AccountSummary> summary();
}
