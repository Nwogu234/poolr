import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend_mode.dart';
import '../data/admin_api.dart';
import 'staff_session.dart';

/// Staff sign-in: password, then a code emailed to them (no authenticator
/// app, the product owner's decision). Also the fresh "Confirm it's you" code before
/// money decisions and rule changes.
abstract interface class AdminAuthRepository {
  StaffSession? get current;
  Stream<StaffSession?> watch();

  /// Checks email and password, then sends the email code.
  /// Throws [AdminApiException] INVALID_INPUT for a wrong email or password.
  Future<void> signInWithPassword(String email, String password);

  /// Finishes sign-in with the emailed 6-digit code.
  Future<void> verifyEmailCode(String code);

  Future<void> sendReauthCode();

  /// Returns true once a fresh session is in place.
  Future<bool> verifyReauthCode(String code);

  Future<void> signOut();
}

/// Sample-data sign-in (debug, tests, or a POOLR_SAMPLE_DATA build): any password of
/// 8+ characters and any 6-digit code work; sam@example.com is an
/// Inspector, ada@example.com an Admin, anyone else is not staff.
class FakeAdminAuthRepository implements AdminAuthRepository {
  FakeAdminAuthRepository({StaffSession? signedIn, DateTime Function()? clock})
    : _session = signedIn,
      _clock = clock ?? DateTime.now;

  static const staff = {
    'sam@example.com': ('staff_sam', 'Sam Okafor', StaffRole.inspector),
    'ada@example.com': ('staff_ada', 'Ada Admin', StaffRole.admin),
  };

  final DateTime Function() _clock;
  final _ctrl = StreamController<StaffSession?>.broadcast();
  StaffSession? _session;
  String? _pendingEmail;

  @override
  StaffSession? get current => _session;

  @override
  Stream<StaffSession?> watch() => _ctrl.stream;

  void _set(StaffSession? s) {
    _session = s;
    _ctrl.add(s);
  }

  @override
  Future<void> signInWithPassword(String email, String password) async {
    if (!email.contains('@') || password.length < 8) {
      throw const AdminApiException('INVALID_INPUT', "That email and password don't match.");
    }
    _pendingEmail = email.trim().toLowerCase();
  }

  @override
  Future<void> verifyEmailCode(String code) async {
    final email = _pendingEmail;
    if (email == null || !RegExp(r'^\d{6}$').hasMatch(code)) {
      throw const AdminApiException('INVALID_INPUT', "That code didn't work. Check it and try again.");
    }
    final s = staff[email];
    _set(
      StaffSession(
        userId: s?.$1 ?? 'user_$email',
        email: email,
        name: s?.$2 ?? email,
        role: s?.$3,
        signedInAt: _clock(),
      ),
    );
    _pendingEmail = null;
  }

  @override
  Future<void> sendReauthCode() async {}

  @override
  Future<bool> verifyReauthCode(String code) async => RegExp(r'^\d{6}$').hasMatch(code);

  @override
  Future<void> signOut() async => _set(null);
}

/// `main` overrides this with `SupabaseAdminAuthRepository` in a Supabase
/// build. The fake sign-in refuses to exist in such a build.
final adminAuthRepositoryProvider = Provider<AdminAuthRepository>((ref) {
  if (ref.watch(backendModeProvider) == BackendMode.supabase) throw SampleDataInRealBuild('FakeAdminAuthRepository');
  return FakeAdminAuthRepository();
});

final staffSessionProvider = StreamProvider<StaffSession?>((ref) async* {
  final repo = ref.watch(adminAuthRepositoryProvider);
  yield repo.current;
  yield* repo.watch();
});
