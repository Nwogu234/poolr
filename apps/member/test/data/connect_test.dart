import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/data/connect/connect_mapper.dart';
import 'package:poolr_member/src/data/connect/supabase_connect_repository.dart';
import 'package:poolr_member/src/data/connect/supabase_pro_repository.dart';
import 'package:poolr_member/src/providers.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../helpers.dart';

const _poolId = '7f1c2a9e-3b4d-4e5f-8a6b-1c2d3e4f5a6b';
const _slug = 'k7m2p9xq4r';

/// `connect_pool` for a member (contract "Returns" + `connect_pool_id`).
Map<String, Object?> _memberPool({int members = 2, String? slug}) => {
  'connect_pool_id': _poolId,
  'vendor_name': 'Tallyroll',
  'vendor_website': null,
  'product_name': null,
  'status': 'open',
  'vendor_id': null,
  'is_member': true,
  'started_by': 'Molar & Co Dental',
  'member_count': members,
  'invite_asks': 1,
  'asked_by_me': true,
  'members': [
    {'business_name': 'Molar & Co Dental', 'is_starter': true, 'joined_at': '2026-12-01T09:00:00Z'},
    {'business_name': 'Bright Dental Ltd', 'is_starter': false, 'joined_at': '2026-12-02T09:00:00Z'},
  ],
  'comments': [
    {
      'id': 'cc_1',
      'parent_id': null,
      'body': 'We pay <b>£40</b> now',
      'created_at': '2026-12-03T10:00:00Z',
      'author_first_name': 'Sam',
      'author_business_name': 'Molar & Co Dental',
      'is_mine': false,
    },
  ],
  'share_slug': ?slug,
};

/// `connect_pool` for a signed-in visitor: initials, no members/comments.
Map<String, Object?> _visitorPool() => {
  'connect_pool_id': _poolId,
  'vendor_name': 'Tallyroll',
  'status': 'open',
  'is_member': false,
  'started_by': 'MC',
  'member_count': 4,
  'invite_asks': 2,
  'asked_by_me': false,
  'members': null,
  'comments': null,
};

void main() {
  late FakePoolrApi api;
  late SupabaseConnectRepository repo;

  setUp(() {
    api = FakePoolrApi();
    repo = SupabaseConnectRepository(api, businessId: () => 'b_bright', pollEvery: const Duration(milliseconds: 40));
  });

  List<(String, String, Map<String, Object?>)> callsTo(String name) => api.calls.where((c) => c.$2 == name).toList();

  group('suggest', () {
    test('calls start-pool-search with the query and maps vendors_on_poolr', () async {
      api.onInvoke(
        'start-pool-search',
        (_) => {
          'vendors_on_poolr': [
            {'vendor_id': 'v_1', 'vendor_name': 'Payflow', 'product_id': 'd_payflow', 'forming_pool_id': 'p_1'},
            {'vendor_id': 'v_2', 'vendor_name': 'No deal'},
          ],
          'suggestion': null,
        },
      );
      api.onRpc('record_search', (_) => {'ok': true});

      final found = await repo.suggest('  payroll for 6 staff ');

      expect(callsTo('start-pool-search').single.$3, {'query': 'payroll for 6 staff'});
      expect(found, hasLength(1));
      expect(found.single.dealId, 'd_payflow');
      expect(found.single.poolId, 'p_1');
      await pumpEventQueue();
      final log = callsTo('record_search').single;
      expect(log.$1, 'rpc');
      expect(log.$3, {'p_query': 'payroll for 6 staff', 'p_results': 2});
      expect(callsTo('log_search'), isEmpty);
    });

    test('record_search failing never reaches the caller', () async {
      api.onInvoke('start-pool-search', (_) => {'vendors_on_poolr': <Object?>[], 'suggestion': 'connect_pool'});
      api.failRpc('record_search', 'INVALID_INPUT');
      final completer = Completer<void>();
      await runZonedGuarded(() async {
        expect(await repo.suggest('a vendor nobody has'), isEmpty);
        await pumpEventQueue();
        completer.complete();
      }, (e, _) => fail('leaked $e'));
      await completer.future;
      expect(callsTo('record_search').single.$3['p_results'], 0);
    });

    test('a failed search shows no suggestions and logs nothing', () async {
      api.onInvoke('start-pool-search', (_) => throw const PoolrRpcException('RATE_LIMITED'));
      expect(await repo.suggest('payroll'), isEmpty);
      await pumpEventQueue();
      expect(callsTo('record_search'), isEmpty);
    });

    test('an empty query calls nothing', () async {
      expect(await repo.suggest('   '), isEmpty);
      expect(api.calls, isEmpty);
    });
  });

  group('lookupVendor', () {
    setUp(() {
      api.table('deals_v', [
        {'product_id': 'd_payflow', 'vendor_name': 'Payflow Ltd', 'name': 'Payroll'},
      ]);
    });

    test('matches deals_v vendor names like vendor_key, with named columns', () async {
      final hit = await repo.lookupVendor(' payflow ');
      expect(hit.onPoolr, isTrue);
      expect(hit.dealId, 'd_payflow');
      expect(hit.name, 'payflow');
      final miss = await repo.lookupVendor('Tallyroll');
      expect(miss.onPoolr, isFalse);
      final reads = callsTo('deals_v');
      expect(reads, hasLength(1), reason: 'the vendor list is reused');
      expect(reads.single.$3['columns'], ['product_id', 'vendor_name']);
    });

    test('vendorKey follows private.vendor_key', () {
      expect(vendorKey('Payflow Ltd.'), 'payflow');
      expect(vendorKey('Smith & Co'), 'smith');
      expect(vendorKey('  Tidy-Books   Limited '), 'tidy books');
    });
  });

  group('start', () {
    test('calls start_connect_pool with every param and keeps share_slug', () async {
      api.onRpc('start_connect_pool', (_) => {'connect_pool_id': _poolId, 'share_slug': _slug});
      api.onRpc('connect_pool', (_) => _memberPool());

      final id = await repo.start(' Tallyroll ');

      expect(id, _poolId);
      expect(callsTo('start_connect_pool').single.$3, {
        'p_vendor_name': 'Tallyroll',
        'p_vendor_website': null,
        'p_product_name': null,
        'p_business_id': 'b_bright',
      });
      final pool = await repo.watch(id).first;
      expect(pool.shareSlug, _slug);
      expect(pool.shareSlug, isNot(pool.id));
    });

    for (final (code, matcher) in [
      ('PRO_REQUIRED', isA<ProRequiredException>()),
      ('INVALID_INPUT', isA<ConnectPoolException>().having((e) => e.code, 'code', ConnectPoolException.invalidName)),
      ('WRONG_STATE', isA<ConnectPoolException>().having((e) => e.code, 'code', ConnectPoolException.wrongState)),
      ('RATE_LIMITED', isA<ConnectPoolException>().having((e) => e.code, 'code', ConnectPoolException.rateLimited)),
      ('NOT_ALLOWED', isA<PoolrRpcException>()),
    ]) {
      test('$code is mapped by code, not text', () async {
        api.failRpc('start_connect_pool', code, hint: 'whatever text');
        await expectLater(repo.start('Tallyroll'), throwsA(matcher));
      });
    }
  });

  group('watch', () {
    test('maps every field a member sees', () async {
      api.onRpc('connect_pool', (_) => _memberPool(slug: _slug));
      final pool = await repo.watch(_poolId).first;

      expect(callsTo('connect_pool').first.$3, {'p_connect_pool_id': _poolId});
      expect(pool.id, _poolId);
      expect(pool.shareSlug, _slug);
      expect(pool.vendorName, 'Tallyroll');
      expect(pool.startedBy, 'Molar & Co Dental');
      expect(pool.memberCount, 2);
      expect(pool.inviteAsks, 1);
      expect(pool.isMember, isTrue);
      expect(pool.askedByMe, isTrue);
      expect(pool.members.map((m) => (m.businessName, m.isStarter)), [
        ('Molar & Co Dental', true),
        ('Bright Dental Ltd', false),
      ]);
      expect(pool.comments.single.id, 'cc_1');
      expect(pool.comments.single.authorBusiness, 'Molar & Co Dental');
      expect(pool.comments.single.body, 'We pay <b>£40</b> now', reason: 'kept as plain text');
    });

    test('visitors get initials and no members or comments', () async {
      api.onRpc('connect_pool', (_) => _visitorPool());
      final pool = await repo.watch(_poolId).first;
      expect(pool.isMember, isFalse);
      expect(pool.startedBy, 'MC');
      expect(pool.memberCount, 4);
      expect(pool.members, isEmpty);
      expect(pool.comments, isEmpty);
    });

    test('a share slug is read with p_share_slug and becomes shareSlug', () async {
      api.onRpc('connect_pool', (_) => _visitorPool());
      final pool = await repo.watch(_slug).first;
      expect(callsTo('connect_pool').single.$3, {'p_share_slug': _slug});
      expect(pool.id, _poolId);
      expect(pool.shareSlug, _slug);
    });

    test('mapper never falls back to the id for shareSlug', () {
      final pool = connectPoolFromJson(_visitorPool(), id: _poolId);
      expect(pool.shareSlug, isEmpty);
    });

    test('mapper hides members and comments unless is_member', () {
      final leaked = {..._memberPool(), 'is_member': false};
      final pool = connectPoolFromJson(leaked, id: _poolId);
      expect(pool.members, isEmpty);
      expect(pool.comments, isEmpty);
    });

    test('polls connect_pool while watched and stops when cancelled', () async {
      var members = 2;
      api.onRpc('connect_pool', (_) => _memberPool(members: members));
      final seen = <int>[];
      final sub = repo.watch(_poolId).listen((p) => seen.add(p.memberCount));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      members = 3;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(seen.first, 2);
      expect(seen, contains(3));
      await sub.cancel();
      final reads = callsTo('connect_pool').length;
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(callsTo('connect_pool').length, reads);
    });

    test('a failed poll keeps the last pool; the first failure is reported', () async {
      var fail = false;
      api.onRpc('connect_pool', (_) => fail ? throw const PoolrRpcException('NETWORK') : _memberPool());
      final events = <Object>[];
      final sub = repo.watch(_poolId).listen(events.add, onError: events.add);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      fail = true;
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await sub.cancel();
      expect(events, everyElement(isA<ConnectPool>()));

      api.failRpc('connect_pool', 'NOT_FOUND');
      await expectLater(repo.watch(_poolId), emitsError(isA<PoolrRpcException>()));
    });
  });

  group('join / leave / comment', () {
    test('join_connect_pool with every param, then the page re-reads', () async {
      var members = 2;
      api.onRpc('connect_pool', (_) => _memberPool(members: members));
      api.onRpc('join_connect_pool', (_) {
        members = 3;
        return {'ok': true};
      });
      final slow = SupabaseConnectRepository(api, businessId: () => 'b_bright', pollEvery: const Duration(hours: 1));
      final seen = <int>[];
      final sub = slow.watch(_poolId).listen((p) => seen.add(p.memberCount));
      await pumpEventQueue();
      await slow.join(_poolId);
      await pumpEventQueue();
      await sub.cancel();
      expect(callsTo('join_connect_pool').single.$3, {'p_connect_pool_id': _poolId, 'p_business_id': 'b_bright'});
      expect(seen, [2, 3]);
    });

    test('join WRONG_STATE and POOL_FULL map to ConnectPoolException', () async {
      api.failRpc('join_connect_pool', 'WRONG_STATE');
      await expectLater(
        repo.join(_poolId),
        throwsA(isA<ConnectPoolException>().having((e) => e.code, 'code', 'WRONG_STATE')),
      );
      api.failRpc('join_connect_pool', 'POOL_FULL');
      await expectLater(
        repo.join(_poolId),
        throwsA(isA<ConnectPoolException>().having((e) => e.code, 'code', 'POOL_FULL')),
      );
    });

    test('leave_connect_pool with every param', () async {
      api.onRpc('leave_connect_pool', (_) => {'ok': true});
      await repo.leave(_poolId);
      expect(callsTo('leave_connect_pool').single.$3, {'p_connect_pool_id': _poolId, 'p_business_id': 'b_bright'});
    });

    test('post_connect_comment with every param; payment details map to CommentException', () async {
      api.onRpc('post_connect_comment', (_) => {'comment_id': 'cc_2'});
      expect(await repo.postComment(_poolId, 'Who else pays monthly?', parentId: 'cc_1'), 'cc_2');
      expect(callsTo('post_connect_comment').single.$3, {
        'p_connect_pool_id': _poolId,
        'p_body': 'Who else pays monthly?',
        'p_parent_id': 'cc_1',
      });
      api.failRpc('post_connect_comment', 'COMMENT_HAS_PAYMENT_DETAILS');
      await expectLater(
        repo.postComment(_poolId, '4242 4242 4242 4242'),
        throwsA(isA<CommentException>().having((e) => e.code, 'code', CommentException.hasPaymentDetails)),
      );
    });
  });

  group('askToInvite', () {
    test('invite_vendor_to_poolr with every param; {ok, asks} is not surfaced', () async {
      api.onRpc('invite_vendor_to_poolr', (_) => {'ok': true, 'asks': 2});
      await repo.askToInvite(_poolId, email: ' hello@example.com ');
      expect(callsTo('invite_vendor_to_poolr').single.$3, {
        'p_connect_pool_id': _poolId,
        'p_business_id': 'b_bright',
        'p_email': 'hello@example.com',
      });
    });

    test('without an email p_email is left out', () async {
      api.onRpc('invite_vendor_to_poolr', (_) => {'ok': true, 'asks': 1});
      await repo.askToInvite(_poolId);
      expect(callsTo('invite_vendor_to_poolr').single.$3, {'p_connect_pool_id': _poolId, 'p_business_id': 'b_bright'});
    });

    for (final code in [VendorInviteException.invalidInput, VendorInviteException.rateLimited]) {
      test('$code maps to VendorInviteException', () async {
        api.failRpc('invite_vendor_to_poolr', code);
        await expectLater(
          repo.askToInvite(_poolId, email: 'x@example.com'),
          throwsA(isA<VendorInviteException>().having((e) => e.code, 'code', code)),
        );
      });
    }
  });

  group('SupabaseProRepository (Backend PR 64)', () {
    late SupabaseProRepository pro;

    setUp(() {
      pro = SupabaseProRepository(api, userId: () => 'u_aisha');
    });

    test('watchIsPro reads profiles for the signed-in person by named columns', () async {
      api.table('profiles', [
        {
          'id': 'u_aisha',
          'is_pro': true,
          'pro_status': 'active',
          'pro_renews_at': '2027-01-06T09:00:00Z',
          'full_name': 'Aisha Okafor',
        },
        {'id': 'u_other', 'is_pro': false, 'pro_status': 'none'},
      ]);
      expect(await pro.watchIsPro().first, isTrue);
      final read = callsTo('profiles').single.$3;
      expect(read['columns'], ['is_pro', 'pro_status', 'pro_renews_at']);
      expect(read['id'], 'u_aisha');
    });

    test('no profile row or pro_status none is not Pro; refresh re-reads', () async {
      api.table('profiles', [
        {'id': 'u_aisha', 'is_pro': false, 'pro_status': 'none', 'pro_renews_at': null},
      ]);
      final seen = <bool>[];
      final sub = pro.watchIsPro().listen(seen.add);
      await pumpEventQueue();
      api.table('profiles', [
        {'id': 'u_aisha', 'is_pro': true, 'pro_status': 'active', 'pro_renews_at': '2027-01-06T09:00:00Z'},
      ]);
      pro.refresh();
      await pumpEventQueue();
      await sub.cancel();
      expect(seen, [false, true]);
    });

    test('status maps every pro_status and pro_renews_at', () async {
      final cases = {
        'none': ProState.none,
        'active': ProState.active,
        'cancelling': ProState.cancelling,
        'past_due': ProState.pastDue,
      };
      for (final MapEntry(key: raw, value: state) in cases.entries) {
        api.table('profiles', [
          {
            'id': 'u_aisha',
            'is_pro': state != ProState.none,
            'pro_status': raw,
            'pro_renews_at': raw == 'none' ? null : '2027-01-06T09:00:00Z',
          },
        ]);
        final s = await pro.status();
        expect(s.state, state, reason: raw);
        expect(s.isPro, state != ProState.none, reason: raw);
        expect(s.renewsAt, raw == 'none' ? isNull : DateTime.utc(2027, 1, 6, 9), reason: raw);
      }
      api.table('profiles', const []);
      expect(await pro.status(), ProStatus.none);
    });

    test('checkout calls pro-checkout with {} and maps client_secret, ephemeral_key, customer_id', () async {
      api.onInvoke(
        'pro-checkout',
        (_) => {'client_secret': 'pi_123_secret_abc', 'ephemeral_key': 'ek_test_456', 'customer_id': 'cus_789'},
      );
      final c = await pro.checkout();
      expect(c.clientSecret, 'pi_123_secret_abc');
      expect(c.ephemeralKey, 'ek_test_456');
      expect(c.customerId, 'cus_789');
      expect(c.toString(), isNot(contains('secret')));
      expect(callsTo('pro-checkout').single.$1, 'invoke');
      expect(callsTo('pro-checkout').single.$3, isEmpty);
    });

    test('checkout with a missing field fails plainly', () async {
      api.onInvoke('pro-checkout', (_) => {'client_secret': 'pi_123_secret_abc'});
      await expectLater(pro.checkout(), throwsFormatException);
    });

    test('checkout REAUTH_REQUIRED becomes ReauthRequiredException', () async {
      api.onInvoke('pro-checkout', (_) => throw const PoolrRpcException(ReauthRequiredException.code));
      await expectLater(pro.checkout(), throwsA(isA<ReauthRequiredException>()));
    });

    for (final code in [ProException.wrongState, ProException.rateLimited, ProException.accountFrozen]) {
      test('checkout $code maps to ProException', () async {
        api.onInvoke('pro-checkout', (_) => throw PoolrRpcException(code, hint: 'server text'));
        await expectLater(pro.checkout(), throwsA(isA<ProException>().having((e) => e.code, 'code', code)));
      });
    }

    test('cancel calls pro-cancel with {}, returns pro_renews_at and re-reads', () async {
      api
        ..table('profiles', [
          {'id': 'u_aisha', 'is_pro': true, 'pro_status': 'cancelling', 'pro_renews_at': '2027-01-06T00:00:00Z'},
        ])
        ..onInvoke('pro-cancel', (_) => {'pro_renews_at': '2027-01-06T00:00:00Z'});
      final seen = <bool>[];
      final sub = pro.watchIsPro().listen(seen.add);
      await pumpEventQueue();
      expect(await pro.cancel(), DateTime.utc(2027, 1, 6));
      await pumpEventQueue();
      await sub.cancel();
      expect(callsTo('pro-cancel').single.$3, isEmpty);
      expect(seen, [true, true]);
    });

    test('cancel WRONG_STATE maps to ProException', () async {
      api.onInvoke('pro-cancel', (_) => throw const PoolrRpcException(ProException.wrongState));
      await expectLater(
        pro.cancel(),
        throwsA(isA<ProException>().having((e) => e.code, 'code', ProException.wrongState)),
      );
    });
  });

  testWidgets('board 10: a vendor name with a web address gets the names message', (tester) async {
    final api = FakePoolrApi()
      ..table('deals_v', const [])
      ..failRpc('start_connect_pool', 'INVALID_INPUT', hint: 'some server text');
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/start',
      overrides: [
        connectRepositoryProvider.overrideWithValue(SupabaseConnectRepository(api, businessId: () => 'b_bright')),
      ],
    );
    await tester.enterText(find.byType(TextField).last, 'www.tallyroll.example.com');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start a Connect pool').last);
    await tester.pumpAndSettle();
    expect(find.text("Names can't contain web or email addresses."), findsOneWidget);
    expect(find.text('some server text'), findsNothing);
  });
}
