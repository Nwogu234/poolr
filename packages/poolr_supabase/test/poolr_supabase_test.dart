import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('mapBackendError', () {
    test('an RPC error code becomes PoolrRpcException with its hint', () {
      final e = mapBackendError(const PostgrestException(message: 'POOL_FULL', hint: 'This pool just filled up.'));
      expect(e, isA<PoolrRpcException>());
      e as PoolrRpcException;
      expect(e.code, 'POOL_FULL');
      expect(e.hint, 'This pool just filled up.');
    });

    for (final code in ['NOT_ALLOWED', 'RATE_LIMITED', 'SECOND_ADMIN_REQUIRED', 'COMMENT_HAS_PAYMENT_DETAILS']) {
      test('$code is carried through', () {
        expect((mapBackendError(PostgrestException(message: code)) as PoolrRpcException).code, code);
      });
    }

    test('REAUTH_REQUIRED becomes ReauthRequiredException', () {
      expect(mapBackendError(const PostgrestException(message: 'REAUTH_REQUIRED')), isA<ReauthRequiredException>());
      expect(
        mapBackendError(const FunctionException(status: 403, details: {'code': 'REAUTH_REQUIRED'})),
        isA<ReauthRequiredException>(),
      );
    });

    test('a Postgres error that is not a contract code is UNKNOWN, never leaking SQL text', () {
      final e = mapBackendError(const PostgrestException(message: 'duplicate key value violates unique constraint'));
      expect((e as PoolrRpcException).code, PoolrRpcException.unknown);
    });

    test('edge function bodies with code or error, as map or JSON text', () {
      expect(
        (mapBackendError(
          const FunctionException(status: 429, details: {'error': 'RATE_LIMITED', 'hint': 'Slow down'}),
        ) as PoolrRpcException).code,
        'RATE_LIMITED',
      );
      final fromText = mapBackendError(
        FunctionException(status: 400, details: jsonEncode({'code': 'INVALID_INPUT'})),
      ) as PoolrRpcException;
      expect(fromText.code, 'INVALID_INPUT');
      expect(fromText.status, 400);
      expect((mapBackendError(const FunctionException(status: 401)) as PoolrRpcException).code, 'AUTH');
    });

    test('auth errors are AUTH', () {
      expect((mapBackendError(const AuthException('Token has expired')) as PoolrRpcException).code, 'AUTH');
    });
  });

  group('PoolrSupabaseConfig', () {
    test('not configured without dart-defines', () {
      expect(const PoolrSupabaseConfig.fromEnvironment().isConfigured, isFalse);
    });

    test('refuses secret keys', () {
      const fakeSecret = 'sb_secret_abc'; // security-reviewed: fake key for the refusal test
      expect(
        () => const PoolrSupabaseConfig(url: 'https://x.supabase.co', publishableKey: fakeSecret).check(),
        throwsStateError,
      );
      const fakeClaim = '{"role":"service_role"}'; // security-reviewed: fake claim for the refusal test
      final payload = base64Url.encode(utf8.encode(fakeClaim)).replaceAll('=', '');
      expect(
        () => PoolrSupabaseConfig(url: 'https://x.supabase.co', publishableKey: 'e30.$payload.sig').check(),
        throwsStateError,
      );
      expect(
        () => const PoolrSupabaseConfig(url: 'http://x.supabase.co', publishableKey: 'sb_publishable_a').check(),
        throwsStateError,
      );
      const PoolrSupabaseConfig(url: 'https://x.supabase.co', publishableKey: 'sb_publishable_abc').check();
    });
  });

  test('signedInAt reads the latest amr timestamp', () {
    String jwt(Object payload) => 'e30.${base64Url.encode(utf8.encode(jsonEncode(payload))).replaceAll('=', '')}.sig';
    final at = SupabaseAuthRepository.signedInAtFromJwt(
      jwt({
        'amr': [
          {'method': 'password', 'timestamp': 1796500000},
          {'method': 'otp', 'timestamp': 1796500300},
        ],
      }),
    );
    expect(at, DateTime.fromMillisecondsSinceEpoch(1796500300 * 1000, isUtc: true));
    expect(SupabaseAuthRepository.signedInAtFromJwt(jwt({'sub': 'x'})), isNull);
    expect(SupabaseAuthRepository.signedInAtFromJwt('nonsense'), isNull);
  });

  group('FakePoolrApi', () {
    test('serves stubs, records calls, fails missing ones with NOT_FOUND', () async {
      final api = FakePoolrApi()..onRpc('vendor_dispute_record', (a) => {'strikes': 0, 'vendor': a['p_vendor_id']});
      expect(await api.rpc<Map<String, Object?>>('vendor_dispute_record', params: {'p_vendor_id': 'v1'}), {
        'strikes': 0,
        'vendor': 'v1',
      });
      expect(api.calls.single.$2, 'vendor_dispute_record');
      expect(() => api.rpc<Object?>('nope'), throwsA(isA<PoolrRpcException>()));
      api.failRpc('pin_comment', 'NOT_ALLOWED');
      expect(
        () => api.rpc<Object?>('pin_comment'),
        throwsA(isA<PoolrRpcException>().having((e) => e.code, 'code', 'NOT_ALLOWED')),
      );
    });

    test('select filters, orders and picks only the listed columns', () async {
      final api = FakePoolrApi()
        ..table('payouts', [
          {'id': 'a', 'vendor_id': 'v1', 'scheduled_for': '2026-12-16', 'secret': 1},
          {'id': 'b', 'vendor_id': 'v1', 'scheduled_for': '2026-12-09', 'secret': 1},
          {'id': 'c', 'vendor_id': 'v2', 'scheduled_for': '2026-12-01', 'secret': 1},
        ]);
      final rows = await api.select('payouts', columns: ['id'], eq: {'vendor_id': 'v1'}, orderBy: 'scheduled_for');
      expect(rows, [
        {'id': 'b'},
        {'id': 'a'},
      ]);
    });
  });

  test('FakePoolrApi stream re-emits on table changes, storage records uploads', () async {
    final api = FakePoolrApi()
      ..table('notifications', [
        {'id': 'n1', 'user_id': 'u1'},
      ]);
    final seen = <int>[];
    final sub = api.stream('notifications', primaryKey: ['id'], eqColumn: 'user_id', eqValue: 'u1').listen((r) {
      seen.add(r.length);
    });
    await pumpEventQueue();
    api.table('notifications', [
      {'id': 'n1', 'user_id': 'u1'},
      {'id': 'n2', 'user_id': 'u1'},
      {'id': 'n3', 'user_id': 'u2'},
    ]);
    await pumpEventQueue();
    expect(seen, [1, 2]);
    await sub.cancel();
    await api.upload('evidence', 'u1/a.png', Uint8List.fromList([1, 2]), contentType: 'image/png');
    expect(api.uploads.keys, ['evidence/u1/a.png']);
    expect(await api.signedUrl('evidence', 'u1/a.png'), contains('evidence/u1/a.png'));
  });

  group('FakeAuthRepository', () {
    test('email code sign-in, reauth keeps the same user, sign-out', () async {
      final auth = FakeAuthRepository();
      await auth.signInWithOtp('tom@payflow.example.com', shouldCreateUser: false);
      expect(auth.codesSentTo, ['tom@payflow.example.com']);
      expect(() => auth.verifyOtp('tom@payflow.example.com', '000000'), throwsA(isA<PoolrRpcException>()));
      final s = await auth.verifyOtp('tom@payflow.example.com', '123456');
      await auth.sendReauthCode();
      await auth.confirmReauthCode('123456');
      expect(auth.current!.userId, s.userId);
      await auth.signOut();
      expect(auth.current, isNull);
    });

    test('password step for the admin portal', () async {
      final auth = FakeAuthRepository();
      expect(() => auth.signInWithPassword('sam@example.com', 'nope'), throwsA(isA<PoolrRpcException>()));
      expect((await auth.signInWithPassword('sam@example.com', 'password')).email, 'sam@example.com');
    });
  });

  test('an unknown database error keeps no hint', () {
    final e = mapBackendError(const PostgrestException(message: 'relation "x" does not exist', hint: 'raw sql detail'));
    expect(e, isA<PoolrRpcException>().having((e) => e.code, 'code', 'UNKNOWN').having((e) => e.hint, 'hint', isNull));
  });

  test('sessions use secure storage on phones and the browser default on the web', () {
    expect(defaultSessionStorage(platform: TargetPlatform.iOS, isWeb: false), isA<SecureSessionStorage>());
    expect(defaultSessionStorage(platform: TargetPlatform.android, isWeb: false), isA<SecureSessionStorage>());
    expect(defaultSessionStorage(platform: TargetPlatform.android, isWeb: true), isNull);
    expect(defaultSessionStorage(platform: TargetPlatform.macOS, isWeb: false), isNull);
  });
}
