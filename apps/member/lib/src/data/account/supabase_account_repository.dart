import 'dart:async';

import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'account_mapper.dart';
import 'install_id.dart';

/// Sign-in and onboarding against Supabase: email codes through the shared
/// [AuthRepository], profile and business through the contract's RPCs.
///
/// After every successful sign-in it calls `register_device` with this
/// install's id (never blocking the sign-in), and on sign-out it removes
/// this install's push token before ending the session.
class SupabaseAccountRepository implements AccountRepository {
  SupabaseAccountRepository({
    required this._api,
    required this._auth,
    required this._installIds,
    Future<String?> Function()? pushToken,
    DateTime Function()? clock,
  }) : _pushToken = pushToken ?? _noPushToken,
       _clock = clock ?? DateTime.now {
    _sub = _auth.sessions().listen(_onSession, onError: (Object _) => _markReady());
  }

  final PoolrApi _api;
  final AuthRepository _auth;
  final InstallIdStore _installIds;
  final Future<String?> Function() _pushToken;
  final DateTime Function() _clock;

  late final StreamSubscription<PoolrSession?> _sub;
  final _controller = StreamController<AppUser?>.broadcast();
  final _ready = Completer<void>();
  AppUser? _user;
  bool _loadFailed = false;

  /// How recent a "Confirm it's you" sign-in must be (C5).
  static const reauthWindow = Duration(minutes: 5);

  static Future<String?> _noPushToken() async => null;

  /// Completes once the session found at start-up (if any) has been turned
  /// into a user, so the first route is right.
  Future<void> get ready => _ready.future;

  void _markReady() {
    if (!_ready.isCompleted) _ready.complete();
  }

  /// True when someone is signed in but their profile and business could
  /// not be read (e.g. offline). Not the same as "no business yet": the
  /// router shows "We couldn't load your account" with "Try again" instead
  /// of the business step, so nobody creates a second business by mistake.
  bool get loadFailed => _loadFailed;

  void _set(AppUser? u, {bool loadFailed = false}) {
    _user = u;
    _loadFailed = u != null && loadFailed;
    _controller.add(u);
  }

  /// The bare session, flagged [loadFailed], when the read fails.
  void _setLoadFailed(PoolrSession s) => _set(AppUser(id: s.userId, email: s.email), loadFailed: true);

  Future<void> _onSession(PoolrSession? s) async {
    try {
      if (s == null) {
        if (_user != null) _set(null);
      } else if (_user?.id != s.userId) {
        _set(await _loadUser(s));
      }
    } on Object {
      if (s != null && _user?.id != s.userId) _setLoadFailed(s);
    } finally {
      _markReady();
    }
  }

  /// "Try again" after [loadFailed]: reads the profile and business again.
  /// Stays [loadFailed] if the read fails again.
  Future<void> retryLoad() async {
    final s = _auth.current;
    if (s == null) {
      _set(null);
      return;
    }
    try {
      _set(await _loadUser(s));
    } on Object {
      _setLoadFailed(s);
    }
  }

  Future<AppUser> _loadUser(PoolrSession s) async {
    final profiles = await _api.select('profiles', columns: const ['id', 'full_name'], eq: {'id': s.userId});
    final memberships = await _api.select(
      'business_members',
      columns: const ['business_id', 'role'],
      eq: {'user_id': s.userId},
    );
    final businessId = pickBusinessId(memberships);
    Map<String, Object?>? business;
    if (businessId != null) {
      final rows = await _api.select(
        'businesses',
        columns: const ['id', 'name', 'company_number'],
        eq: {'id': businessId},
      );
      business = rows.isEmpty ? null : rows.first;
    }
    return userFromRows(
      id: s.userId,
      email: s.email,
      profile: profiles.isEmpty ? null : profiles.first,
      business: business,
    );
  }

  /// `register_device` with this install's stable id. Failures are
  /// swallowed: a sign-in must never fail because of it.
  Future<void> _registerDevice() async {
    try {
      final id = await installId(_installIds);
      await _api.rpc<Object?>('register_device', params: {'p_device_id': id});
    } on Object {
      // Best effort; the next sign-in tries again.
    }
  }

  void dispose() {
    _sub.cancel();
    _controller.close();
  }

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> watchUser() async* {
    yield _user;
    yield* _controller.stream;
  }

  @override
  Future<void> sendEmailCode(String email, {required bool createUser}) =>
      _auth.signInWithOtp(email, shouldCreateUser: createUser);

  @override
  Future<AppUser> verifyEmailCode(String email, String code) async {
    final PoolrSession session;
    try {
      session = await _auth.verifyOtp(email, code);
    } on PoolrRpcException catch (e) {
      if (e.code == PoolrRpcException.auth) throw const AuthCodeException('invalid');
      rethrow;
    }
    try {
      _set(await _loadUser(session));
    } on Object {
      // Signed in, but the account couldn't be read: the router shows the
      // retry page, never the business step.
      _setLoadFailed(session);
    }
    unawaited(_registerDevice());
    return _user!;
  }

  @override
  Future<void> sendReauthCode() async {
    if (_auth.current == null) throw StateError('Not signed in');
    await _auth.sendReauthCode();
  }

  @override
  Future<void> confirmReauthCode(String code) async {
    final before = _auth.current;
    if (before == null) throw StateError('Not signed in');
    try {
      await _auth.confirmReauthCode(code);
    } on PoolrRpcException catch (e) {
      if (e.code == PoolrRpcException.auth) throw const AuthCodeException('invalid');
      rethrow;
    }
    final after = _auth.current;
    if (after == null || after.userId != before.userId) {
      throw const AuthCodeException('different_user');
    }
    final at = after.signedInAt;
    if (at != null && _clock().difference(at).abs() > reauthWindow) {
      throw const AuthCodeException('not_fresh');
    }
    unawaited(_registerDevice());
  }

  // CONTRACT GAP: the shared AuthRepository has no Apple or Google sign-in
  // yet (spec: "email code, Apple or Google"). Until it does, these refuse.
  @override
  Future<AppUser> signInWithApple() => throw UnsupportedError('Apple sign-in is not available yet');

  @override
  Future<AppUser> signInWithGoogle() => throw UnsupportedError('Google sign-in is not available yet');

  @override
  Future<void> signOut() async {
    try {
      final token = await _pushToken();
      if (token != null && token.isNotEmpty) {
        await _api.rpc<Object?>('remove_push_token', params: {'p_token': token});
      }
    } on Object {
      // Never keep someone signed in because the token couldn't be removed.
    }
    await _auth.signOut();
    _set(null);
  }

  /// A company number goes to `company-lookup` (UK, Companies House); a
  /// name goes to `companies-house-lookup`. Refusals (rate limit, network)
  /// show as no matches: the field has no error line on O4.
  @override
  Future<List<CompanyMatch>> searchCompanies(String query) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    try {
      if (looksLikeCompanyNumber(q)) {
        final r = await _api.invoke<Map<String, Object?>>(
          'company-lookup',
          body: {'country_code': 'GB', 'company_number': q.replaceAll(' ', '')},
        );
        final match = companyFromLookup(r);
        return match == null ? const [] : [match];
      }
      // CONTRACT GAP: `companies-house-lookup` is listed under the vendor
      // portal ("signed in, no business needed") and not yet in
      // supabase/functions; O4 needs search by name.
      final r = await _api.invoke<Map<String, Object?>>('companies-house-lookup', body: {'query': q});
      return companiesFromSearch(r);
    } on PoolrRpcException {
      return const [];
    }
  }

  /// `complete_profile`, then `create_business` with the picked company
  /// (name, number, town and postcode as `company-lookup` gave them).
  /// A name the backend refuses (`INVALID_INPUT`, e.g. it holds a web or
  /// email address) throws [TeamException] with [TeamException.invalidInput],
  /// which the screens show as "Names can't contain web or email addresses."
  @override
  Future<AppUser> createBusiness({
    required String fullName,
    required CompanyMatch company,
    required SizeBand size,
    required String countryCode,
  }) async {
    final me = _auth.current;
    if (me == null) throw StateError('Not signed in');
    await _api.rpc<Object?>('complete_profile', params: {'p_full_name': fullName.trim()});
    final Object? r;
    try {
      r = await _api.rpc<Object?>(
        'create_business',
        params: {
          'p_name': company.name,
          'p_country_code': countryCode,
          'p_company_number': company.companyNumber,
          'p_size_band': sizeBandValue(size),
          'p_postcode': company.postcode,
          'p_town': company.locality,
        },
      );
    } on PoolrRpcException catch (e) {
      if (e.code == TeamException.invalidInput) throw const TeamException(TeamException.invalidInput);
      rethrow;
    }
    final businessId = r is Map ? r['business_id'] as String? : null;
    final u = (_user ?? AppUser(id: me.userId, email: me.email)).copyWith(
      fullName: fullName.trim(),
      businessId: businessId,
      businessName: company.name,
      companyNumber: company.companyNumber,
    );
    _set(u);
    return u;
  }

  @override
  Future<List<Category>> categories() async {
    final rows = await _api.select('categories', columns: const ['id', 'slug', 'name'], orderBy: 'name');
    return [for (final r in rows) categoryFromRow(r)];
  }

  @override
  Future<void> setInterests(Set<String> categoryIds) =>
      _api.rpc<Object?>('set_interests', params: {'p_category_ids': categoryIds.toList()..sort()});
}
