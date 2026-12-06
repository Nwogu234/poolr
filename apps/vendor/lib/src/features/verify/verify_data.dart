import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The business from sign-up step 1, as board V0 shows it. Holds no bank
/// details: those live only in the form's widget state.
class SignUpBusiness {
  const SignUpBusiness({
    required this.legalName,
    required this.companyNumber,
    required this.country,
    required this.currency,
  });

  /// Registered name at Companies House ("Clearcall Ltd").
  final String legalName;

  /// Companies House number ("13998201").
  final String companyNumber;
  final String country;
  final String currency;
}

/// Clearcall Ltd from the board. Replaced by the applicant's own step 1
/// answers when sign-up is wired.
final signUpBusinessProvider = Provider<SignUpBusiness>(
  (ref) => const SignUpBusiness(
    legalName: 'Clearcall Ltd',
    companyNumber: '13998201',
    country: 'United Kingdom',
    currency: 'GBP',
  ),
);
