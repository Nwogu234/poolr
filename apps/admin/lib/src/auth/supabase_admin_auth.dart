import 'dart:async';

import 'package:poolr_core/poolr_core.dart' show ReauthRequiredException;
import 'package:poolr_supabase/poolr_supabase.dart';

import '../data/admin_api.dart';
import 'admin_auth_repository.dart';
import 'staff_session.dart';

/// Staff sign-in on Supabase, the two steps the server enforces
/// (docs/contract/api-contract.md, "Staff sign in"):
///
/// 1. password (`signInWithPassword`), then `staff_password_ok()`, which
///    returns a one-time staff token, then an email code is sent;
/// 2. the email code (`verifyOtp`), then `staff_session_start(token)`.
///
/// Every later "Confirm it's you" code starts a new Supabase session, so
/// `staff_session_start(token)` is called again after it.
///
/// The token lives only in this object's memory: never in a provider, URL,
/// storage or log, and it is dropped on sign-out. Reloading the page loses
/// it, so a session found at start without a token is signed out (the
/// person signs in again). The password is used once and never kept.
class SupabaseAdminAuthRepository implements AdminAuthRepository {
  SupabaseAdminAuthRepository(this._auth, this._api) {
    _sub = _auth.sessions().listen((s) {
      if (s == null && _session != null) _set(null);
    });
    // No token survives a reload, so a leftover session can't do staff work.
    if (_auth.current != null) unawaited(_auth.signOut());
  }

  final AuthRepository _auth;
  final PoolrApi _api;
  late final StreamSubscription<PoolrSession?> _sub;
  final _ctrl = StreamController<StaffSession?>.broadcast();

  StaffSession? _session;
  String? _token;
  String? _pendingEmail;
  DateTime? _passwordAt;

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
    await _clear();
    final PoolrSession signedIn;
    try {
      signedIn = await _auth.signInWithPassword(email, password);
    } on PoolrRpcException catch (e) {
      if (e.code == PoolrRpcException.auth) {
        throw const AdminApiException('INVALID_INPUT', "That email and password don't match.");
      }
      throw AdminApiException(e.code, e.hint);
    }
    try {
      final r = (await _api.rpc<Object?>('staff_password_ok')).asMap;
      final token = r['token'];
      if (r['ok'] != true || token is! String || token.isEmpty) throw const PoolrRpcException('NOT_ALLOWED');
      _token = token;
      _passwordAt = signedIn.signedInAt ?? DateTime.now();
      _pendingEmail = signedIn.email.isEmpty ? email.trim() : signedIn.email;
      await _auth.signInWithOtp(_pendingEmail!, shouldCreateUser: false);
    } on PoolrRpcException catch (e) {
      await _clear();
      throw AdminApiException(e.code, e.hint ?? (e.code == 'NOT_ALLOWED' ? _notStaff : null));
    }
  }

  static const _notStaff = "This account isn't set up as Poolr staff. Ask an admin to add you.";

  @override
  Future<void> verifyEmailCode(String code) async {
    final email = _pendingEmail;
    if (email == null || _token == null) {
      throw const AdminApiException('NOT_ALLOWED', 'Please start again with your password.');
    }
    final PoolrSession s;
    try {
      s = await _auth.verifyOtp(email, code);
    } on PoolrRpcException catch (e) {
      if (e.code == PoolrRpcException.auth) {
        throw const AdminApiException('INVALID_INPUT', "That code didn't work. Check it and try again.");
      }
      throw AdminApiException(e.code, e.hint);
    }
    await _startStaffSession();
    final StaffRole? role;
    final String name;
    try {
      final rows = await _api.select(
        'staff',
        columns: const ['role', 'display_name', 'active'],
        eq: {'user_id': s.userId},
        limit: 1,
      );
      final row = rows.where((r) => r['active'] == true).firstOrNull;
      role = StaffRole.parse(row?['role'] as String?);
      name = row?['display_name'] as String? ?? s.email;
    } on PoolrRpcException catch (e) {
      await signOut();
      throw AdminApiException(e.code, e.hint);
    }
    _pendingEmail = null;
    _set(StaffSession(userId: s.userId, email: s.email, name: name, role: role, signedInAt: _passwordAt!));
  }

  /// Links the current Supabase session to the password step. Any refusal
  /// means starting again from the password.
  Future<void> _startStaffSession() async {
    final token = _token;
    try {
      if (token == null) throw const PoolrRpcException('NOT_ALLOWED');
      await _api.rpc<Object?>('staff_session_start', params: {'p_token': token});
    } on PoolrRpcException catch (e) {
      await signOut();
      throw AdminApiException(
        e.code == 'RATE_LIMITED' ? e.code : 'NOT_ALLOWED',
        e.hint ?? 'Please start again with your password.',
      );
    } on ReauthRequiredException {
      await signOut();
      throw const AdminApiException('NOT_ALLOWED', 'Please start again with your password.');
    }
  }

  @override
  Future<void> sendReauthCode() async {
    try {
      await _auth.sendReauthCode();
    } on PoolrRpcException catch (e) {
      throw AdminApiException(e.code, e.hint);
    }
  }

  @override
  Future<bool> verifyReauthCode(String code) async {
    try {
      await _auth.confirmReauthCode(code);
    } on PoolrRpcException catch (e) {
      if (e.code == PoolrRpcException.auth && _auth.current != null) return false;
      await signOut();
      throw AdminApiException(e.code, e.hint);
    }
    await _startStaffSession();
    return true;
  }

  @override
  Future<void> signOut() async {
    await _clear();
    _set(null);
  }

  Future<void> _clear() async {
    _token = null;
    _pendingEmail = null;
    _passwordAt = null;
    if (_auth.current != null) await _auth.signOut();
  }

  /// For tests.
  Future<void> dispose() async {
    await _sub.cancel();
    await _ctrl.close();
  }
}
