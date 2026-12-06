import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth.dart';
import 'errors.dart';

/// [AuthRepository] over Supabase Auth email OTP.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._auth);

  final GoTrueClient _auth;

  static PoolrSession? _toSession(Session? s) => s == null
      ? null
      : PoolrSession(userId: s.user.id, email: s.user.email ?? '', signedInAt: signedInAtFromJwt(s.accessToken));

  /// Latest `amr[].timestamp` in the access token (seconds since 1970).
  static DateTime? signedInAtFromJwt(String jwt) {
    final parts = jwt.split('.');
    if (parts.length != 3) return null;
    try {
      final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
      final amr = payload is Map ? payload['amr'] : null;
      if (amr is! List) return null;
      final stamps = [
        for (final m in amr)
          if (m is Map && m['timestamp'] is num) (m['timestamp'] as num).toInt(),
      ];
      if (stamps.isEmpty) return null;
      final latest = stamps.reduce((a, b) => a > b ? a : b);
      return DateTime.fromMillisecondsSinceEpoch(latest * 1000, isUtc: true);
    } on FormatException {
      return null;
    }
  }

  @override
  PoolrSession? get current => _toSession(_auth.currentSession);

  @override
  Stream<PoolrSession?> sessions() async* {
    yield current;
    yield* _auth.onAuthStateChange.map((s) => _toSession(s.session));
  }

  @override
  Future<PoolrSession> signInWithPassword(String email, String password) async {
    try {
      final r = await _auth.signInWithPassword(email: email.trim(), password: password);
      final s = _toSession(r.session);
      if (s == null) throw const PoolrRpcException(PoolrRpcException.auth);
      return s;
    } on PoolrRpcException {
      rethrow;
    } on Object catch (e) {
      throw mapBackendError(e);
    }
  }

  @override
  Future<void> signInWithOtp(String email, {bool shouldCreateUser = true}) async {
    try {
      await _auth.signInWithOtp(email: email.trim(), shouldCreateUser: shouldCreateUser);
    } on AuthException catch (e) {
      // Sign-in only: an unknown email is not an error the user should see.
      if (!shouldCreateUser && (e.code == 'otp_disabled' || e.code == 'user_not_found')) return;
      throw mapBackendError(e);
    } on Object catch (e) {
      throw mapBackendError(e);
    }
  }

  @override
  Future<PoolrSession> verifyOtp(String email, String code) async {
    try {
      final r = await _auth.verifyOTP(email: email.trim(), token: code.trim(), type: OtpType.email);
      final s = _toSession(r.session);
      if (s == null) throw const PoolrRpcException(PoolrRpcException.auth);
      return s;
    } on PoolrRpcException {
      rethrow;
    } on Object catch (e) {
      throw mapBackendError(e);
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> sendReauthCode() async {
    final me = current;
    if (me == null || me.email.isEmpty) throw const PoolrRpcException(PoolrRpcException.auth);
    await signInWithOtp(me.email, shouldCreateUser: false);
  }

  @override
  Future<void> confirmReauthCode(String code) async {
    final me = current;
    if (me == null) throw const PoolrRpcException(PoolrRpcException.auth);
    final fresh = await verifyOtp(me.email, code);
    if (fresh.userId != me.userId) {
      await signOut();
      throw const PoolrRpcException(PoolrRpcException.auth, hint: 'That code was for a different account.');
    }
  }
}
