import 'dart:async';

import 'auth.dart';
import 'errors.dart';

/// In-memory [AuthRepository] for tests and sample-data runs. Any email
/// gets the code [code]; [password] signs in with password.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    PoolrSession? signedIn,
    this.code = '123456',
    this.password = 'password',
    DateTime Function()? clock,
  }) : _current = signedIn,
       _clock = clock ?? DateTime.now;

  final String code;
  final String password;
  final DateTime Function() _clock;
  PoolrSession? _current;
  final _changes = StreamController<PoolrSession?>.broadcast();

  /// Emails a code was sent to, oldest first.
  final List<String> codesSentTo = [];

  void _set(PoolrSession? s) {
    _current = s;
    _changes.add(s);
  }

  PoolrSession _sessionFor(String email) =>
      PoolrSession(userId: 'u_${email.trim().toLowerCase()}', email: email.trim(), signedInAt: _clock());

  @override
  PoolrSession? get current => _current;

  @override
  Stream<PoolrSession?> sessions() async* {
    yield _current;
    yield* _changes.stream;
  }

  @override
  Future<void> signInWithOtp(String email, {bool shouldCreateUser = true}) async => codesSentTo.add(email.trim());

  @override
  Future<PoolrSession> verifyOtp(String email, String code) async {
    if (code.trim() != this.code) throw const PoolrRpcException(PoolrRpcException.auth);
    final s = _sessionFor(email);
    _set(s);
    return s;
  }

  @override
  Future<PoolrSession> signInWithPassword(String email, String password) async {
    if (password != this.password) throw const PoolrRpcException(PoolrRpcException.auth);
    final s = _sessionFor(email);
    _set(s);
    return s;
  }

  @override
  Future<void> signOut() async => _set(null);

  @override
  Future<void> sendReauthCode() async {
    final me = _current;
    if (me == null) throw const PoolrRpcException(PoolrRpcException.auth);
    codesSentTo.add(me.email);
  }

  @override
  Future<void> confirmReauthCode(String code) async {
    final me = _current;
    if (me == null || code.trim() != this.code) throw const PoolrRpcException(PoolrRpcException.auth);
    _set(PoolrSession(userId: me.userId, email: me.email, signedInAt: _clock()));
  }
}
