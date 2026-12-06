import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/data/account/account_mapper.dart';
import 'package:poolr_member/src/data/account/install_id.dart';
import 'package:poolr_member/src/data/account/supabase_account_repository.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

const _email = 'aisha@example.com';
const _uid = 'u_$_email';

/// A FakeAuthRepository whose "Confirm it's you" can be made to land on
/// another account, or on a stale session.
class _TrickAuth extends FakeAuthRepository {
  _TrickAuth({super.clock});

  PoolrSession? forced;
  PoolrSession? afterReauth;

  @override
  PoolrSession? get current => forced ?? super.current;

  @override
  Future<void> confirmReauthCode(String code) async {
    await super.confirmReauthCode(code);
    if (afterReauth != null) forced = afterReauth;
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 6, 19);
  late FakePoolrApi api;
  late FakeAuthRepository auth;
  late MemoryInstallIdStore ids;
  String? pushToken;

  SupabaseAccountRepository repo({AuthRepository? withAuth}) => SupabaseAccountRepository(
    api: api,
    auth: withAuth ?? auth,
    installIds: ids,
    pushToken: () async => pushToken,
    clock: () => now,
  );

  List<(String, String, Map<String, Object?>)> callsTo(String name) => [
    for (final c in api.calls)
      if (c.$2 == name) c,
  ];

  setUp(() {
    api = FakePoolrApi()
      ..onRpc('register_device', (_) => {'new_device': false})
      ..onRpc('remove_push_token', (_) => {'ok': true})
      ..table('profiles', [
        {'id': _uid, 'full_name': 'Aisha Okafor', 'job_title': null},
      ])
      ..table('business_members', [
        {'business_id': 'b_other', 'user_id': _uid, 'role': 'can_join'},
        {'business_id': 'b_bright', 'user_id': _uid, 'role': 'owner'},
      ])
      ..table('businesses', [
        {'id': 'b_bright', 'name': 'Bright Dental Ltd', 'company_number': '09876543'},
        {'id': 'b_other', 'name': 'Other Ltd', 'company_number': '11111111'},
      ]);
    auth = FakeAuthRepository(clock: () => now);
    ids = MemoryInstallIdStore();
    pushToken = null;
  });

  group('email code sign-up and sign-in (O2/O3/O8)', () {
    test('sign-up sends a code that may create the account', () async {
      await repo().sendEmailCode(_email, createUser: true);
      expect(auth.codesSentTo, [_email]);
    });

    test('sign-in never creates an account', () async {
      final spy = _SpyAuth();
      await repo(withAuth: spy).sendEmailCode(_email, createUser: false);
      expect(spy.shouldCreateUser, isFalse);
    });

    test('a right code signs in and loads profile and owned business with named columns', () async {
      final r = repo();
      final u = await r.verifyEmailCode(_email, '123456');
      expect(u.id, _uid);
      expect(u.email, _email);
      expect(u.fullName, 'Aisha Okafor');
      expect(u.businessId, 'b_bright');
      expect(u.businessName, 'Bright Dental Ltd');
      expect(u.companyNumber, '09876543');
      expect(u.isOnboarded, isTrue);
      expect(r.currentUser?.id, _uid);
      expect(callsTo('profiles').first.$3, {
        'columns': ['id', 'full_name'],
        'id': _uid,
      });
      expect(callsTo('business_members').first.$3, {
        'columns': ['business_id', 'role'],
        'user_id': _uid,
      });
      expect(callsTo('businesses').first.$3, {
        'columns': ['id', 'name', 'company_number'],
        'id': 'b_bright',
      });
    });

    test('a new person (no profile yet) is signed in but not onboarded', () async {
      api
        ..table('profiles', [])
        ..table('business_members', []);
      final u = await repo().verifyEmailCode(_email, '123456');
      expect(u.isOnboarded, isFalse);
      expect(u.fullName, isNull);
    });

    test('a wrong code is an AuthCodeException', () async {
      expect(() => repo().verifyEmailCode(_email, '000000'), throwsA(isA<AuthCodeException>()));
    });

    test('watchUser emits the signed-in user', () async {
      final r = repo();
      final seen = <String?>[];
      final sub = r.watchUser().listen((u) => seen.add(u?.id));
      await pumpEventQueue();
      await r.verifyEmailCode(_email, '123456');
      await pumpEventQueue();
      await sub.cancel();
      expect(seen.first, isNull);
      expect(seen.last, _uid);
    });

    test('a saved session at start-up becomes the user before ready completes', () async {
      final signedIn = FakeAuthRepository(
        signedIn: PoolrSession(userId: _uid, email: _email, signedInAt: now),
      );
      final r = repo(withAuth: signedIn);
      await r.ready;
      expect(r.currentUser?.businessId, 'b_bright');
    });
  });

  group('register_device after every sign-in', () {
    test('called with a new random id, stored and reused next time', () async {
      final r = repo();
      await r.verifyEmailCode(_email, '123456');
      await pumpEventQueue();
      final first = callsTo('register_device');
      expect(first, hasLength(1));
      final id = first.single.$3['p_device_id']! as String;
      expect(id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
      expect(ids.value, id);

      await r.signOut();
      await r.verifyEmailCode(_email, '123456');
      await pumpEventQueue();
      expect(callsTo('register_device').map((c) => c.$3), [
        {'p_device_id': id},
        {'p_device_id': id},
      ]);
    });

    test('uses the id already in secure storage', () async {
      ids.value = 'install-1';
      await repo().verifyEmailCode(_email, '123456');
      await pumpEventQueue();
      expect(callsTo('register_device').single.$3, {'p_device_id': 'install-1'});
    });

    test('a failing register_device never blocks sign-in', () async {
      api.failRpc('register_device', 'RATE_LIMITED');
      final u = await repo().verifyEmailCode(_email, '123456');
      await pumpEventQueue();
      expect(u.id, _uid);
    });

    test('also after "Confirm it\'s you"', () async {
      ids.value = 'install-1';
      final r = repo();
      await r.verifyEmailCode(_email, '123456');
      await r.confirmReauthCode('123456');
      await pumpEventQueue();
      expect(callsTo('register_device'), hasLength(2));
    });
  });

  group('C5 "Confirm it\'s you"', () {
    test('sends a code to the signed-in email only', () async {
      final r = repo();
      await r.verifyEmailCode(_email, '123456');
      auth.codesSentTo.clear();
      await r.sendReauthCode();
      expect(auth.codesSentTo, [_email]);
    });

    test('refuses when nobody is signed in', () async {
      expect(() => repo().sendReauthCode(), throwsStateError);
      expect(() => repo().confirmReauthCode('123456'), throwsStateError);
    });

    test('a right code for the same user completes', () async {
      final r = repo();
      await r.verifyEmailCode(_email, '123456');
      await r.confirmReauthCode('123456');
    });

    test('a wrong code is an AuthCodeException', () async {
      final r = repo();
      await r.verifyEmailCode(_email, '123456');
      expect(() => r.confirmReauthCode('999999'), throwsA(isA<AuthCodeException>()));
    });

    test('a session for a different user is refused', () async {
      final trick = _TrickAuth(clock: () => now);
      final r = repo(withAuth: trick);
      await r.verifyEmailCode(_email, '123456');
      trick.afterReauth = PoolrSession(userId: 'u_someone_else', email: 'x@example.com', signedInAt: now);
      expect(() => r.confirmReauthCode('123456'), throwsA(isA<AuthCodeException>()));
    });

    test('a session older than 5 minutes is refused', () async {
      final trick = _TrickAuth(clock: () => now);
      final r = repo(withAuth: trick);
      await r.verifyEmailCode(_email, '123456');
      trick.afterReauth = PoolrSession(
        userId: _uid,
        email: _email,
        signedInAt: now.subtract(const Duration(minutes: 6)),
      );
      expect(() => r.confirmReauthCode('123456'), throwsA(isA<AuthCodeException>()));
    });
  });

  group('sign-out', () {
    test('removes this install\'s push token, then signs out', () async {
      pushToken = 'fcm-token-1';
      final r = repo();
      await r.verifyEmailCode(_email, '123456');
      await r.signOut();
      expect(callsTo('remove_push_token').single.$3, {'p_token': 'fcm-token-1'});
      expect(auth.current, isNull);
      expect(r.currentUser, isNull);
    });

    test('no push token: no remove_push_token call', () async {
      final r = repo();
      await r.verifyEmailCode(_email, '123456');
      await r.signOut();
      expect(callsTo('remove_push_token'), isEmpty);
      expect(auth.current, isNull);
    });

    test('a failing remove_push_token still signs out', () async {
      pushToken = 'fcm-token-1';
      api.failRpc('remove_push_token', 'NETWORK');
      final r = repo();
      await r.verifyEmailCode(_email, '123456');
      await r.signOut();
      expect(auth.current, isNull);
    });
  });

  group('onboarding O4/O5', () {
    const company = CompanyMatch(
      name: 'Harlow Physio Ltd',
      companyNumber: '12345678',
      status: 'Active',
      locality: 'Leeds',
      postcode: 'LS6 2AB',
    );

    setUp(() {
      api
        ..table('profiles', [])
        ..table('business_members', [])
        ..onRpc('complete_profile', (_) => {'profile': <String, Object?>{}})
        ..onRpc('create_business', (_) => {'business_id': 'b_new'});
    });

    test('complete_profile then create_business with every param', () async {
      final r = repo();
      await r.verifyEmailCode(_email, '123456');
      final u = await r.createBusiness(
        fullName: ' Sam Harlow ',
        company: company,
        size: SizeBand.twoToNine,
        countryCode: 'GB',
      );
      final names = [
        for (final c in api.calls)
          if (c.$1 == 'rpc' && c.$2 != 'register_device') c.$2,
      ];
      expect(names, ['complete_profile', 'create_business']);
      expect(callsTo('complete_profile').single.$3, {'p_full_name': 'Sam Harlow'});
      expect(callsTo('create_business').single.$3, {
        'p_name': 'Harlow Physio Ltd',
        'p_country_code': 'GB',
        'p_company_number': '12345678',
        'p_size_band': '2-9',
        'p_postcode': 'LS6 2AB',
        'p_town': 'Leeds',
      });
      expect(u.businessId, 'b_new');
      expect(u.fullName, 'Sam Harlow');
      expect(u.businessName, 'Harlow Physio Ltd');
      expect(u.isOnboarded, isTrue);
      expect(r.currentUser?.isOnboarded, isTrue);
    });

    test('INVALID_INPUT on the business name -> TeamException(invalidInput)', () async {
      api.failRpc('create_business', 'INVALID_INPUT', hint: "Names can't contain web or email addresses.");
      final r = repo();
      await r.verifyEmailCode(_email, '123456');
      expect(
        () => r.createBusiness(fullName: 'Sam', company: company, size: SizeBand.justMe, countryCode: 'GB'),
        throwsA(isA<TeamException>().having((e) => e.code, 'code', TeamException.invalidInput)),
      );
    });

    test('other codes pass through', () async {
      api.failRpc('create_business', 'RATE_LIMITED');
      final r = repo();
      await r.verifyEmailCode(_email, '123456');
      expect(
        () => r.createBusiness(fullName: 'Sam', company: company, size: SizeBand.justMe, countryCode: 'GB'),
        throwsA(isA<PoolrRpcException>().having((e) => e.code, 'code', 'RATE_LIMITED')),
      );
    });

    test('size bands', () {
      expect(SizeBand.values.map(sizeBandValue), ['1', '2-9', '10-49', '50+']);
    });

    test('a company number is looked up with company-lookup', () async {
      api.onInvoke(
        'company-lookup',
        (_) => {
          'supported': true,
          'found': true,
          'company_number': '12345678',
          'active': true,
          'name': 'HARLOW PHYSIO LTD',
          'status': 'active',
          'type': 'ltd',
          'incorporated_on': '2019-03-01',
          'town': 'Leeds',
          'postcode': 'LS6 2AB',
          'sic_codes': ['86900'],
        },
      );
      final m = await repo().searchCompanies('12345678');
      expect(callsTo('company-lookup').single.$3, {'country_code': 'GB', 'company_number': '12345678'});
      expect(m.single.name, 'HARLOW PHYSIO LTD');
      expect(m.single.companyNumber, '12345678');
      expect(m.single.status, 'Active');
      expect(m.single.isActive, isTrue);
      expect(m.single.place, 'Leeds LS6');
    });

    test('a number not found, or another country, gives no matches', () async {
      api.onInvoke('company-lookup', (_) => {'supported': true, 'found': false, 'company_number': '00000001'});
      expect(await repo().searchCompanies('SC000001'), isEmpty);
      expect(companyFromLookup({'supported': false}), isNull);
    });

    test('a name is searched with companies-house-lookup', () async {
      api.onInvoke(
        'companies-house-lookup',
        (_) => {
          'results': [
            {
              'name': 'Harlow Physio Ltd',
              'company_number': '12345678',
              'status': 'active',
              'locality': 'Leeds',
              'postcode': 'LS6 2AB',
              'incorporated_on': '2019-03-01',
            },
          ],
        },
      );
      final m = await repo().searchCompanies('harlow');
      expect(callsTo('companies-house-lookup').single.$3, {'query': 'harlow'});
      expect(m.single.place, 'Leeds LS6');
    });

    test('a refused lookup (e.g. RATE_LIMITED) shows no matches; short queries call nothing', () async {
      api.onInvoke('companies-house-lookup', (_) => throw const PoolrRpcException('RATE_LIMITED'));
      expect(await repo().searchCompanies('harlow'), isEmpty);
      final before = api.calls.length;
      expect(await repo().searchCompanies('h'), isEmpty);
      expect(api.calls.length, before);
    });

    test('categories read named columns', () async {
      api.table('categories', [
        {'id': 'c2', 'slug': 'phones', 'name': 'Phones', 'icon': 'x'},
        {'id': 'c1', 'slug': 'card', 'name': 'Card payments', 'icon': 'y'},
      ]);
      final cats = await repo().categories();
      expect(callsTo('categories').single.$3, {
        'columns': ['id', 'slug', 'name'],
      });
      expect(cats.map((c) => c.name), ['Card payments', 'Phones']);
      expect(cats.first.slug, 'card');
    });

    test('set_interests sends the ids', () async {
      api.onRpc('set_interests', (_) => {'count': 2});
      await repo().setInterests({'c2', 'c1'});
      expect(callsTo('set_interests').single.$3, {
        'p_category_ids': ['c1', 'c2'],
      });
    });
  });

  test('randomUuidV4 is version 4', () {
    expect(randomUuidV4(Random(1)), matches(RegExp(r'^[0-9a-f-]{14}4[0-9a-f-]{21}$')));
  });
}

class _SpyAuth extends FakeAuthRepository {
  bool? shouldCreateUser;

  @override
  Future<void> signInWithOtp(String email, {bool shouldCreateUser = true}) async {
    this.shouldCreateUser = shouldCreateUser;
  }
}
