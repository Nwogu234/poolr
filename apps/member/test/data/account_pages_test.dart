import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/data/account/account_pages_mapper.dart';
import 'package:poolr_member/src/data/account/supabase_account_summary_repository.dart';
import 'package:poolr_member/src/data/account/supabase_privacy_repository.dart';
import 'package:poolr_member/src/data/account/supabase_standing_repository.dart';
import 'package:poolr_member/src/data/account/supabase_team_repository.dart';
import 'package:poolr_member/src/features/account/account_providers.dart';
import 'package:poolr_member/src/features/account/business_team_providers.dart';
import 'package:poolr_member/src/features/account/privacy_providers.dart';
import 'package:poolr_member/src/features/account/standing_providers.dart';
import 'package:poolr_member/src/routes.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../helpers.dart';

const _uid = 'u_aisha';
const _bid = 'b_bright';

/// Contract-shaped rows (docs/contract/data-model.md, api-contract.md).
FakePoolrApi _api() => FakePoolrApi()
  ..table('businesses', [
    {
      'id': _bid,
      'name': 'Bright Dental Ltd',
      'country_code': 'GB',
      'company_number': '09876543',
      'sector': 'Dental practice',
      'size_band': '2_9',
      'postcode': 'LS1 5HD',
      'town': 'Leeds',
      'verified_at': '2026-11-02T10:00:00Z',
    },
  ])
  ..table('countries', [
    {'code': 'GB', 'name': 'United Kingdom', 'currency': 'GBP', 'vat_rate_bps': 2000},
    {'code': 'US', 'name': 'United States', 'currency': 'USD', 'vat_rate_bps': null},
  ])
  ..table('business_members', [
    {'business_id': _bid, 'user_id': _uid, 'role': 'owner', 'monthly_limit_minor': null},
    {'business_id': _bid, 'user_id': 'u_james', 'role': 'can_join', 'monthly_limit_minor': 10000},
    {'business_id': _bid, 'user_id': 'u_ruth', 'role': 'invoices_only', 'monthly_limit_minor': null},
  ])
  ..table('profiles', [
    {'id': _uid, 'full_name': 'Aisha Okafor', 'job_title': 'Practice owner', 'standing': 'long_standing'},
  ])
  ..table('team_invites', [
    {
      'id': 'i_1',
      'business_id': _bid,
      'email': 'sam@brightdental.co.uk',
      'member_role': 'invoices_only',
      'expires_at': '2026-12-15T00:00:00Z',
      'accepted_at': null,
    },
    {
      'id': 'i_old',
      'business_id': _bid,
      'email': 'expired@brightdental.co.uk',
      'member_role': 'can_join',
      'expires_at': '2026-11-01T00:00:00Z',
      'accepted_at': null,
    },
    {
      'id': 'i_done',
      'business_id': _bid,
      'email': 'ruth@brightdental.co.uk',
      'member_role': 'invoices_only',
      'expires_at': '2026-12-20T00:00:00Z',
      'accepted_at': '2026-12-01T09:00:00Z',
    },
  ])
  ..table('disputes', [
    {'id': 'd1', 'business_id': _bid, 'status': 'open'},
    {'id': 'd2', 'business_id': _bid, 'status': 'vendor_replied'},
    {'id': 'd3', 'business_id': _bid, 'status': 'decided'},
    {'id': 'd4', 'business_id': 'b_other', 'status': 'open'},
  ])
  ..onRpc(
    'my_pools_summary',
    (_) => <String, Object?>{
      'currency': 'GBP',
      'monthly_total_minor': 7400,
      'saved_this_year_minor': 31200,
      'next_payment': {
        'amount_minor': 2400,
        'due_at': '2026-12-12T09:00:00Z',
        'product_name': 'Xero',
        'vendor_name': 'Xero',
      },
    },
  )
  ..onRpc('update_business', (_) => <String, Object?>{'business': <String, Object?>{}})
  ..onRpc('invite_teammate', (_) => <String, Object?>{'invite_id': 'i_new'})
  ..onRpc('set_teammate_role', (_) => <String, Object?>{'ok': true})
  ..onRpc('remove_teammate', (_) => <String, Object?>{'ok': true})
  ..onInvoke(
    'export-data',
    (_) => <String, Object?>{
      'download_url':
          'https://ubaonghkqrjhpcqsnzfu.supabase.co/storage/v1/object/sign/exports/u_aisha/poolr-data.json?token=t',
      'expires_at': '2026-12-06T19:15:00Z',
    },
  );

Iterable<(String, String, Map<String, Object?>)> _named(FakePoolrApi api, String kind, String name) =>
    api.calls.where((c) => c.$1 == kind && c.$2 == name);

SupabaseTeamRepository _team(FakePoolrApi api) =>
    SupabaseTeamRepository(api, userId: () => _uid, businessId: () => _bid, now: () => DateTime.utc(2026, 12, 6, 19));

void main() {
  group('mapper', () {
    test('standing and roles from wire values', () {
      expect(standingFrom('member'), Standing.member);
      expect(standingFrom('trusted'), Standing.trusted);
      expect(standingFrom('long_standing'), Standing.longStanding);
      expect(standingFrom(null), Standing.member);
      expect(memberRoleFrom('owner'), MemberRole.owner);
      expect(memberRoleFrom('can_join'), MemberRole.canJoin);
      expect(memberRoleFrom('invoices_only'), MemberRole.invoicesOnly);
      expect(teamRoleFrom('invoices_only'), TeamRole.invoicesOnly);
      expect(teamRoleFrom('can_join'), TeamRole.canJoin);
      expect(teamRoleFrom('owner'), TeamRole.owner);
    });

    test('next payment: Money + UTC time, or nothing', () {
      final (amount, due) = nextPaymentFrom({
        'currency': 'GBP',
        'next_payment': {'amount_minor': 2400, 'due_at': '2026-12-12T09:00:00Z'},
      });
      expect(amount, const Money(2400, 'GBP'));
      expect(due, DateTime.utc(2026, 12, 12, 9));
      expect(due!.isUtc, isTrue);
      expect(nextPaymentFrom({'currency': 'GBP', 'next_payment': null}), (null, null));
    });

    test('US business has no VAT rate: 0', () {
      final d = businessDetailsFrom(
        {'id': 'b', 'name': 'Acme', 'country_code': 'US'},
        {'name': 'United States', 'currency': 'USD', 'vat_rate_bps': null},
      );
      expect(d.vatRateBps, 0);
      expect(d.currency, 'USD');
      expect(d.address, '');
      expect(d.companyNumber, '');
    });

    test('export link must be an absolute URL', () {
      expect(exportLinkFrom({'download_url': 'https://x.supabase.co/a'}).host, 'x.supabase.co');
      expect(() => exportLinkFrom({'expires_at': 'x'}), throwsFormatException);
      expect(() => exportLinkFrom({'download_url': 'not a link'}), throwsFormatException);
      expect(() => exportLinkFrom(null), throwsFormatException);
    });
  });

  group('SupabaseAccountSummaryRepository', () {
    test('reads role, verified, standing, team, next payment and open disputes', () async {
      final api = _api();
      final s = await SupabaseAccountSummaryRepository(api, userId: () => _uid, businessId: () => _bid).summary();

      expect(s.role, MemberRole.owner);
      expect(s.businessVerified, isTrue);
      expect(s.standing, Standing.longStanding);
      expect(s.teamSize, 3);
      expect(s.nextPayment, const Money(2400, 'GBP'));
      expect(s.nextPaymentAt, DateTime.utc(2026, 12, 12, 9));
      expect(s.openDisputes, 2);
      // CONTRACT GAP fallbacks.
      expect(s.paymentsDue, 0);
      expect(s.passkeyOnThisDevice, isFalse);

      expect(_named(api, 'rpc', 'my_pools_summary').single.$3, {'p_business_id': _bid});
      expect(_named(api, 'select', 'business_members').single.$3, {
        'columns': ['user_id', 'role'],
        'business_id': _bid,
      });
      expect(_named(api, 'select', 'businesses').single.$3, {
        'columns': ['id', 'verified_at'],
        'id': _bid,
      });
      expect(_named(api, 'select', 'profiles').single.$3, {
        'columns': ['id', 'standing'],
        'id': _uid,
      });
      expect(_named(api, 'select', 'disputes').single.$3, {
        'columns': ['id', 'status'],
        'business_id': _bid,
      });
    });

    test('unverified business, nothing scheduled', () async {
      final api = _api()
        ..table('businesses', [
          {'id': _bid, 'verified_at': null},
        ])
        ..onRpc('my_pools_summary', (_) => <String, Object?>{'currency': 'GBP', 'next_payment': null});
      final s = await SupabaseAccountSummaryRepository(api, userId: () => _uid, businessId: () => _bid).summary();
      expect(s.businessVerified, isFalse);
      expect(s.nextPayment, isNull);
      expect(s.nextPaymentAt, isNull);
    });
  });

  group('SupabaseStandingRepository', () {
    test('level from profiles.standing, name from businesses; counts unknown', () async {
      final api = _api();
      final s = await SupabaseStandingRepository(api, userId: () => _uid, businessId: () => _bid).myStanding();
      expect(s.level, Standing.longStanding);
      expect(s.businessName, 'Bright Dental Ltd');
      expect(s.detailsKnown, isFalse);
      expect(_named(api, 'select', 'profiles').single.$3, {
        'columns': ['id', 'standing'],
        'id': _uid,
      });
      expect(_named(api, 'select', 'businesses').single.$3, {
        'columns': ['id', 'name'],
        'id': _bid,
      });
    });
  });

  group('SupabaseTeamRepository', () {
    test('watch maps business, country, members and pending invites', () async {
      final api = _api();
      final team = await _team(api).watch().first;

      final b = team.business;
      expect(b.id, _bid);
      expect(b.name, 'Bright Dental Ltd');
      expect(b.companyNumber, '09876543');
      expect(b.address, 'Leeds LS1 5HD');
      expect(b.sector, 'Dental practice');
      expect(b.staff, 0);
      expect(b.countryName, 'United Kingdom');
      expect(b.currency, 'GBP');
      expect(b.vatRateBps, 2000);
      expect(b.shownToMembersAs, 'Bright Dental Ltd');

      expect(team.members.map((m) => (m.userId, m.role, m.isYou)), [
        (_uid, TeamRole.owner, true),
        ('u_james', TeamRole.canJoin, false),
        ('u_ruth', TeamRole.invoicesOnly, false),
      ]);
      final me = team.members.first;
      expect(me.fullName, 'Aisha Okafor');
      expect(me.jobTitle, 'Practice owner');
      // CONTRACT GAP: other people's profiles aren't readable.
      expect(team.members[1].fullName, '');
      expect(team.youAreOwner, isTrue);

      expect(team.invites.map((i) => (i.id, i.email, i.role)), [
        ('i_1', 'sam@brightdental.co.uk', TeamRole.invoicesOnly),
      ]);
      expect(team.teamMonthlyLimit.isZero, isTrue);

      expect(_named(api, 'select', 'businesses').single.$3, {
        'columns': ['id', 'name', 'country_code', 'company_number', 'sector', 'postcode', 'town'],
        'id': _bid,
      });
      expect(_named(api, 'select', 'business_members').single.$3, {
        'columns': ['user_id', 'role', 'monthly_limit_minor'],
        'business_id': _bid,
      });
      expect(_named(api, 'select', 'profiles').single.$3, {
        'columns': ['id', 'full_name', 'job_title'],
        'id': _uid,
      });
      expect(_named(api, 'select', 'countries').single.$3, {
        'columns': ['code', 'name', 'currency', 'vat_rate_bps'],
        'code': 'GB',
      });
      expect(_named(api, 'select', 'team_invites').single.$3, {
        'columns': ['id', 'email', 'member_role', 'expires_at', 'accepted_at'],
        'business_id': _bid,
      });
    });

    test('a teammate who is not the owner does not read team_invites', () async {
      final api = _api();
      final team = await SupabaseTeamRepository(api, userId: () => 'u_james', businessId: () => _bid).watch().first;
      expect(team.youAreOwner, isFalse);
      expect(team.invites, isEmpty);
      expect(_named(api, 'select', 'team_invites'), isEmpty);
    });

    test('renameBusiness calls update_business with p_name and re-reads', () async {
      final api = _api();
      final repo = _team(api);
      final two = repo.watch().take(2).toList();
      await pumpEventQueue();
      await repo.renameBusiness('  Bright Dental Group  ');
      final seen = await two.timeout(const Duration(seconds: 2));
      expect(seen.last.business.id, _bid);
      expect(_named(api, 'rpc', 'update_business').single.$3, {'p_business_id': _bid, 'p_name': 'Bright Dental Group'});
      expect(seen, hasLength(2));
    });

    test('watch can be cancelled after a change', () async {
      final api = _api();
      final repo = _team(api);
      final seen = <BusinessTeam>[];
      final sub = repo.watch().listen(seen.add);
      await pumpEventQueue();
      await repo.remove('u_ruth');
      await pumpEventQueue();
      await sub.cancel().timeout(const Duration(seconds: 2));
      expect(seen, hasLength(2));
    });

    test('renameBusiness: INVALID_INPUT -> TeamException(invalidInput)', () async {
      final api = _api()
        ..failRpc('update_business', 'INVALID_INPUT', hint: "Names can't contain web or email addresses.");
      await expectLater(
        _team(api).renameBusiness('brightdental.co.uk'),
        throwsA(isA<TeamException>().having((e) => e.code, 'code', TeamException.invalidInput)),
      );
    });

    test('renameBusiness refuses an empty name without calling', () async {
      final api = _api();
      await expectLater(_team(api).renameBusiness('   '), throwsA(isA<TeamException>()));
      expect(_named(api, 'rpc', 'update_business'), isEmpty);
    });

    test('invite calls invite_teammate with email and role', () async {
      final api = _api();
      await _team(api).invite(' sam@brightdental.co.uk ', TeamRole.canJoin);
      expect(_named(api, 'rpc', 'invite_teammate').single.$3, {
        'p_business_id': _bid,
        'p_email': 'sam@brightdental.co.uk',
        'p_role': 'can_join',
      });
    });

    test('invite as owner is refused without calling', () async {
      final api = _api();
      await expectLater(
        _team(api).invite('x@y.com', TeamRole.owner),
        throwsA(isA<TeamException>().having((e) => e.code, 'code', TeamException.invalidInput)),
      );
      expect(_named(api, 'rpc', 'invite_teammate'), isEmpty);
    });

    test('REAUTH_REQUIRED passes through as ReauthRequiredException', () async {
      final api = _api()
        ..onRpc('invite_teammate', (_) => throw const ReauthRequiredException())
        ..onRpc('set_teammate_role', (_) => throw const ReauthRequiredException())
        ..onRpc('remove_teammate', (_) => throw const ReauthRequiredException());
      final repo = _team(api);
      await expectLater(repo.invite('a@b.com', TeamRole.canJoin), throwsA(isA<ReauthRequiredException>()));
      await expectLater(repo.changeRole('u_james', TeamRole.invoicesOnly), throwsA(isA<ReauthRequiredException>()));
      await expectLater(repo.remove('u_james'), throwsA(isA<ReauthRequiredException>()));
    });

    test('other codes become TeamException with the same code', () async {
      final api = _api()
        ..failRpc('invite_teammate', 'RATE_LIMITED')
        ..failRpc('set_teammate_role', 'WRONG_STATE')
        ..failRpc('remove_teammate', 'NOT_ALLOWED');
      final repo = _team(api);
      Matcher code(String c) => throwsA(isA<TeamException>().having((e) => e.code, 'code', c));
      await expectLater(repo.invite('a@b.com', TeamRole.canJoin), code('RATE_LIMITED'));
      await expectLater(repo.changeRole(_uid, TeamRole.canJoin), code('WRONG_STATE'));
      await expectLater(repo.remove('u_james'), code(TeamException.notAllowed));
    });

    test('changeRole sends set_teammate_role and keeps the current limit', () async {
      final api = _api();
      await _team(api).changeRole('u_james', TeamRole.invoicesOnly);
      expect(_named(api, 'select', 'business_members').single.$3, {
        'columns': ['user_id', 'monthly_limit_minor'],
        'business_id': _bid,
        'user_id': 'u_james',
      });
      expect(_named(api, 'rpc', 'set_teammate_role').single.$3, {
        'p_business_id': _bid,
        'p_user_id': 'u_james',
        'p_role': 'invoices_only',
        'p_monthly_limit_minor': 10000,
      });
    });

    test('changeRole with no limit leaves p_monthly_limit_minor out', () async {
      final api = _api();
      await _team(api).changeRole('u_ruth', TeamRole.canJoin);
      expect(_named(api, 'rpc', 'set_teammate_role').single.$3, {
        'p_business_id': _bid,
        'p_user_id': 'u_ruth',
        'p_role': 'can_join',
      });
    });

    test('remove calls remove_teammate', () async {
      final api = _api();
      await _team(api).remove('u_ruth');
      expect(_named(api, 'rpc', 'remove_teammate').single.$3, {'p_business_id': _bid, 'p_user_id': 'u_ruth'});
    });
  });

  group('SupabasePrivacyRepository', () {
    test('exportMyData invokes export-data with {} and returns the link', () async {
      final api = _api();
      final link = await SupabasePrivacyRepository(api).exportMyData();
      expect(_named(api, 'invoke', 'export-data').single.$3, isEmpty);
      expect(link.scheme, 'https');
      expect(link.host, 'ubaonghkqrjhpcqsnzfu.supabase.co');
      expect(link.path, contains('/exports/u_aisha/'));
    });

    test('exportMyData: REAUTH_REQUIRED and RATE_LIMITED reach the caller', () async {
      final reauth = _api()..onInvoke('export-data', (_) => throw const ReauthRequiredException());
      await expectLater(SupabasePrivacyRepository(reauth).exportMyData(), throwsA(isA<ReauthRequiredException>()));
      final limited = _api()..onInvoke('export-data', (_) => throw const PoolrRpcException('RATE_LIMITED'));
      await expectLater(
        SupabasePrivacyRepository(limited).exportMyData(),
        throwsA(isA<PoolrRpcException>().having((e) => e.code, 'code', 'RATE_LIMITED')),
      );
    });

    test('contract gaps fall back: no devices, initials off, no unlock', () async {
      final repo = SupabasePrivacyRepository(_api());
      expect(await repo.devices(), isEmpty);
      expect(await repo.showInitials(), isFalse);
      expect((await repo.appUnlock()).enabled, isFalse);
      await expectLater(repo.setShowInitials(true), throwsUnsupportedError);
    });
  });

  group('screens on the Supabase repositories', () {
    testWidgets('Account hub hides the payments-on-time line when unknown', (tester) async {
      final api = _api();
      await pumpMemberApp(
        tester,
        user: aisha,
        location: Routes.account,
        overrides: [
          accountSummaryRepositoryProvider.overrideWithValue(
            SupabaseAccountSummaryRepository(api, userId: () => _uid, businessId: () => _bid),
          ),
        ],
      );
      expect(find.textContaining('payments on time'), findsNothing);
      expect(find.text('Business verified'), findsOneWidget);
    });

    testWidgets('Standing shows the level and hides unknown counts', (tester) async {
      final api = _api();
      await pumpMemberApp(
        tester,
        user: aisha,
        location: Routes.standing,
        overrides: [
          standingRepositoryProvider.overrideWithValue(
            SupabaseStandingRepository(api, userId: () => _uid, businessId: () => _bid),
          ),
        ],
      );
      expect(find.text('Bright Dental Ltd'), findsOneWidget);
      expect(find.text('Long-standing member'), findsOneWidget);
      expect(find.text('0 of 0'), findsNothing);
      expect(find.textContaining('Standing only drops for missed payments'), findsOneWidget);
    });

    testWidgets('Business and team hides unknown lines and names teammates by role', (tester) async {
      final api = _api();
      await pumpMemberApp(
        tester,
        user: aisha,
        location: Routes.businessTeam,
        overrides: [teamRepositoryProvider.overrideWithValue(_team(api))],
      );
      expect(find.text('Leeds LS1 5HD'), findsOneWidget);
      expect(find.text('Dental practice'), findsOneWidget);
      expect(find.textContaining('staff'), findsNothing);
      expect(find.text('Monthly limit for team pools'), findsNothing);
      expect(find.text('Aisha Okafor'), findsOneWidget);
      expect(find.text('sam@brightdental.co.uk'), findsOneWidget);
    });

    testWidgets('Privacy hides the devices line when none are known', (tester) async {
      final api = _api();
      await pumpMemberApp(
        tester,
        user: aisha,
        location: Routes.privacy,
        overrides: [privacyRepositoryProvider.overrideWithValue(SupabasePrivacyRepository(api))],
      );
      expect(find.text('iPhone, MacBook'), findsNothing);
    });
  });
}
