import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_admin/src/auth/admin_auth_repository.dart';
import 'package:poolr_admin/src/auth/staff_session.dart';
import 'package:poolr_admin/src/auth/supabase_admin_auth.dart';
import 'package:poolr_admin/src/backend_mode.dart';
import 'package:poolr_admin/src/data/admin_api.dart';
import 'package:poolr_admin/src/data/supabase_admin_api.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

const _email = 'ada@example.com';

/// A backend where ada@example.com is an active admin.
FakePoolrApi _backend({String token = 'tok_1'}) {
  final api = FakePoolrApi()
    ..onRpc('staff_password_ok', (_) => {'ok': true, 'token': token, 'code_within_minutes': 15})
    ..onRpc('staff_session_start', (_) => {'ok': true})
    ..table('staff', [
      {'user_id': 'u_$_email', 'role': 'admin', 'display_name': 'Ada Admin', 'active': true},
    ]);
  return api;
}

List<Map<String, Object?>> _rpcCalls(FakePoolrApi api, String name) => [
  for (final (kind, n, args) in api.calls)
    if (kind == 'rpc' && n == name) args,
];

void main() {
  group('sample data can never be used in a Supabase build', () {
    test('the fake API and fake sign-in refuse to exist', () {
      final c = ProviderContainer(overrides: [backendModeProvider.overrideWithValue(BackendMode.supabase)]);
      addTearDown(c.dispose);
      expect(() => c.read(adminApiProvider), throwsA(anything));
      expect(() => c.read(adminAuthRepositoryProvider), throwsA(anything));
    });

    test('sample mode still gets the fakes', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(adminAuthRepositoryProvider), isA<FakeAdminAuthRepository>());
    });

    test('a release build without Supabase needs the explicit sample-data flag', () {
      expect(sampleDataAllowed(release: true), isFalse);
      expect(sampleDataAllowed(release: false), isTrue);
    });
  });

  group('SupabaseAdminApi', () {
    test('RPCs pass through with their params', () async {
      final api = FakePoolrApi()..onRpc('risk_queue', (p) => {'items': const <Object?>[], 'echo': p});
      final r = await SupabaseAdminApi(api).rpc('risk_queue', {'p_filter': 'all'});
      expect((r! as Map)['echo'], {'p_filter': 'all'});
    });

    test('table reads become selects of the listed columns only', () async {
      final api = FakePoolrApi()
        ..table('inspections', [
          {'id': 'a', 'status': 'in_review', 'created_at': '2026-12-02', 'secret': 'x'},
          {'id': 'b', 'status': 'in_review', 'created_at': '2026-12-01', 'secret': 'y'},
          {'id': 'c', 'status': 'published', 'created_at': '2026-11-01', 'secret': 'z'},
        ]);
      final rows = await SupabaseAdminApi(api)
          .rpc('table:inspections', {'status': 'in_review', 'order': 'created_at.asc', 'limit': 1});
      final row = ((rows! as List).single as Map).cast<String, Object?>();
      expect(row['id'], 'b');
      expect(row.containsKey('secret'), isFalse);
      final (_, table, args) = api.calls.single;
      expect(table, 'inspections');
      expect(args['columns'], SupabaseAdminApi.tableColumns['inspections']);
      expect(args['status'], 'in_review');
      expect(args.containsKey('order'), isFalse);
    });

    test('a table the portal does not read is refused', () async {
      expect(
        () => SupabaseAdminApi(FakePoolrApi()).rpc('table:profiles'),
        throwsA(isA<AdminApiException>().having((e) => e.code, 'code', 'NOT_FOUND')),
      );
    });

    test('contract errors arrive as AdminApiException with the code', () async {
      final api = FakePoolrApi()
        ..failRpc('decide_approval', 'REAUTH_REQUIRED')
        ..failRpc('decide_dispute', 'RATE_LIMITED', hint: 'Later');
      final admin = SupabaseAdminApi(api);
      await expectLater(
        admin.rpc('decide_approval'),
        throwsA(isA<AdminApiException>().having((e) => e.code, 'code', 'REAUTH_REQUIRED')),
      );
      await expectLater(
        admin.rpc('decide_dispute'),
        throwsA(isA<AdminApiException>().having((e) => (e.code, e.message), 'code', ('RATE_LIMITED', 'Later'))),
      );
    });

    test('fixture-only reads answer empty and never reach the server', () async {
      final api = FakePoolrApi();
      expect(await SupabaseAdminApi(api).rpc('fixture:vetting_ai_precheck'), isEmpty);
      expect(api.calls, isEmpty);
    });
  });

  group('SupabaseAdminAuthRepository (password, then email code)', () {
    test('password, staff_password_ok, code, then staff_session_start with the token', () async {
      final auth = FakeAuthRepository();
      final api = _backend();
      final repo = SupabaseAdminAuthRepository(auth, api);
      addTearDown(repo.dispose);

      await repo.signInWithPassword(_email, 'password');
      expect(_rpcCalls(api, 'staff_password_ok'), hasLength(1));
      expect(auth.codesSentTo, [_email]);
      expect(repo.current, isNull);

      await repo.verifyEmailCode('123456');
      expect(_rpcCalls(api, 'staff_session_start').single, {'p_token': 'tok_1'});
      expect(repo.current!.role, StaffRole.admin);
      expect(repo.current!.name, 'Ada Admin');
    });

    test('Confirm it\'s you links the new session again with the same token', () async {
      final auth = FakeAuthRepository();
      final api = _backend();
      final repo = SupabaseAdminAuthRepository(auth, api);
      addTearDown(repo.dispose);
      await repo.signInWithPassword(_email, 'password');
      await repo.verifyEmailCode('123456');

      await repo.sendReauthCode();
      expect(await repo.verifyReauthCode('000000'), isFalse);
      expect(await repo.verifyReauthCode('123456'), isTrue);
      expect(_rpcCalls(api, 'staff_session_start'), [
        {'p_token': 'tok_1'},
        {'p_token': 'tok_1'},
      ]);
    });

    test('a wrong password reads plainly', () async {
      final repo = SupabaseAdminAuthRepository(FakeAuthRepository(), _backend());
      addTearDown(repo.dispose);
      await expectLater(
        repo.signInWithPassword(_email, 'nope'),
        throwsA(isA<AdminApiException>().having((e) => e.code, 'code', 'INVALID_INPUT')),
      );
    });

    test('not staff (or the 24-hour wait) at the password step signs out', () async {
      final auth = FakeAuthRepository();
      final api = _backend()..failRpc('staff_password_ok', 'NOT_ALLOWED', hint: 'Your password changed recently.');
      final repo = SupabaseAdminAuthRepository(auth, api);
      addTearDown(repo.dispose);
      await expectLater(
        repo.signInWithPassword(_email, 'password'),
        throwsA(
          isA<AdminApiException>().having((e) => (e.code, e.message), 'code', (
            'NOT_ALLOWED',
            'Your password changed recently.',
          )),
        ),
      );
      expect(auth.current, isNull);
      expect(auth.codesSentTo, isEmpty);
    });

    test('a refused staff_session_start signs out and asks to start again', () async {
      final auth = FakeAuthRepository();
      final api = _backend()..failRpc('staff_session_start', 'NOT_ALLOWED');
      final repo = SupabaseAdminAuthRepository(auth, api);
      addTearDown(repo.dispose);
      await repo.signInWithPassword(_email, 'password');
      await expectLater(
        repo.verifyEmailCode('123456'),
        throwsA(isA<AdminApiException>().having((e) => e.message, 'message', 'Please start again with your password.')),
      );
      expect(auth.current, isNull);
      expect(repo.current, isNull);
    });

    test('a code without the password step first is refused', () async {
      final repo = SupabaseAdminAuthRepository(FakeAuthRepository(), _backend());
      addTearDown(repo.dispose);
      await expectLater(
        repo.verifyEmailCode('123456'),
        throwsA(isA<AdminApiException>().having((e) => e.code, 'code', 'NOT_ALLOWED')),
      );
    });

    test('someone with no staff row is signed in without a role (No access page)', () async {
      final api = _backend()..table('staff', const []);
      final repo = SupabaseAdminAuthRepository(FakeAuthRepository(), api);
      addTearDown(repo.dispose);
      await repo.signInWithPassword(_email, 'password');
      await repo.verifyEmailCode('123456');
      expect(repo.current!.isStaff, isFalse);
    });

    test('sign out forgets the token, so a later code cannot renew the session', () async {
      final auth = FakeAuthRepository();
      final api = _backend();
      final repo = SupabaseAdminAuthRepository(auth, api);
      addTearDown(repo.dispose);
      await repo.signInWithPassword(_email, 'password');
      await repo.verifyEmailCode('123456');
      await repo.signOut();
      expect(repo.current, isNull);
      expect(auth.current, isNull);
      // Signed in again by some other route, the old token is gone.
      await auth.signInWithPassword(_email, 'password');
      await expectLater(repo.verifyReauthCode('123456'), throwsA(isA<AdminApiException>()));
      expect(_rpcCalls(api, 'staff_session_start'), hasLength(1));
    });

    test('a session left from before a reload is signed out (no token survives)', () async {
      final auth = FakeAuthRepository(
        signedIn: const PoolrSession(userId: 'u_x', email: _email),
      );
      final repo = SupabaseAdminAuthRepository(auth, _backend());
      addTearDown(repo.dispose);
      await Future<void>.delayed(Duration.zero);
      expect(auth.current, isNull);
      expect(repo.current, isNull);
    });
  });
}
