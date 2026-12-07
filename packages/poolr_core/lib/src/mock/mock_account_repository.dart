import 'dart:async';

import '../models/account.dart';
import '../repositories/account_repository.dart';
import 'sample_data.dart';

/// In-memory sign-in for development and tests. Any 6-digit code except
/// 000000 is accepted.
class MockAccountRepository implements AccountRepository {
  MockAccountRepository({AppUser? signedIn}) : _user = signedIn;

  AppUser? _user;
  final _controller = StreamController<AppUser?>.broadcast();
  final Set<String> interests = {};

  /// C5 codes sent, and when the session was last freshly confirmed.
  int reauthCodesSent = 0;
  DateTime? reauthedAt;

  void _set(AppUser? u) {
    _user = u;
    _controller.add(u);
  }

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> watchUser() async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  Future<void> sendEmailCode(String email, {required bool createUser}) async {}

  @override
  Future<AppUser> verifyEmailCode(String email, String code) async {
    if (!RegExp(r'^\d{6}$').hasMatch(code) || code == '000000') {
      throw const AuthCodeException('invalid');
    }
    final u = AppUser(id: 'u_${email.hashCode}', email: email);
    _set(u);
    return u;
  }

  @override
  Future<void> sendReauthCode() async {
    if (_user == null) throw StateError('Not signed in');
    reauthCodesSent++;
  }

  @override
  Future<void> confirmReauthCode(String code) async {
    if (_user == null) throw StateError('Not signed in');
    if (!RegExp(r'^\d{6}$').hasMatch(code) || code == '000000') {
      throw const AuthCodeException('invalid');
    }
    reauthedAt = DateTime.now();
  }

  @override
  Future<AppUser> signInWithApple() async {
    const u = AppUser(id: 'u_apple', email: 'sam@example.com');
    _set(u);
    return u;
  }

  @override
  Future<AppUser> signInWithGoogle() async {
    const u = AppUser(id: 'u_google', email: 'sam@example.com');
    _set(u);
    return u;
  }

  @override
  Future<void> signOut() async => _set(null);

  @override
  Future<List<CompanyMatch>> searchCompanies(String query) async {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return const [];
    const all = [SampleData.harlowPhysio];
    final found = all.where((c) => c.name.toLowerCase().contains(q) || c.companyNumber.contains(q)).toList();
    if (found.isNotEmpty) return found;
    // Sample data has one real-looking company. So that anyone can finish
    // sign-up on a sample build, any other name comes back as a made-up match.
    final typed = query.trim();
    final name = RegExp(r'\b(ltd|limited|plc|llp)\.?$', caseSensitive: false).hasMatch(typed) ? typed : '$typed Ltd';
    return [CompanyMatch(name: name, companyNumber: '00000000', status: 'Active', locality: 'Sample town')];
  }

  @override
  Future<AppUser> createBusiness({
    required String fullName,
    required CompanyMatch company,
    required SizeBand size,
    required String countryCode,
  }) async {
    final u = (_user ?? const AppUser(id: 'u_local', email: '')).copyWith(
      fullName: fullName,
      businessId: 'b_${company.companyNumber}',
      businessName: company.name,
      companyNumber: company.companyNumber,
    );
    _set(u);
    return u;
  }

  @override
  Future<List<Category>> categories() async => SampleData.interestCategories;

  @override
  Future<void> setInterests(Set<String> categoryIds) async {
    interests
      ..clear()
      ..addAll(categoryIds);
  }
}
