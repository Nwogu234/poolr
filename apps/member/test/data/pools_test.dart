import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/data/pools/supabase_comments_repository.dart';
import 'package:poolr_member/src/data/pools/supabase_pools_repository.dart';
import 'package:poolr_member/src/providers.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../helpers.dart';

const biz = 'b_bright';

/// Contract-shaped rows (docs/contract/api-contract.md "Returns").
Map<String, Object?> myPoolRow({
  String seatId = 's1',
  String seatStatus = 'active',
  String poolId = 'p1',
  String poolStatus = 'live',
  String productId = 'prod1',
  int seatsNow = 4,
  String? leavesAt,
}) => {
  'seat_id': seatId,
  'seat_status': seatStatus,
  'pool_id': poolId,
  'pool_number': 2,
  'pool_status': poolStatus,
  'share_slug': 'shieldbox-kettle',
  'product_id': productId,
  'product_name': 'Shieldbox Backup',
  'deal_type': 'monthly',
  'vendor_name': 'Shieldbox',
  'vendor_logo_path': null,
  'grade': 'outstanding',
  'seats_now': seatsNow,
  'start_at': 3,
  'price_now_minor': 2400,
  'next_tier': {'seats': 5, 'price_minor': 2200},
  'normal_price_minor': 4000,
  'currency': 'GBP',
  'next_bill_at': '2026-12-12T00:00:00Z',
  'leaves_at': leavesAt,
  'committed_until': null,
};

final members = [
  {
    'seat_id': 's9',
    'business_name': 'Kettle & Co',
    'business_logo_path': null,
    'first_name': 'Sam',
    'standing': 'trusted',
    'status': 'active',
    'joined_at': '2026-09-01T09:00:00Z',
    'is_mine': false,
  },
  {
    'seat_id': 's1',
    'business_name': 'Bright Dental Ltd',
    'business_logo_path': null,
    'first_name': 'Aisha',
    'standing': 'member',
    'status': 'active',
    'joined_at': '2026-09-03T09:00:00Z',
    'is_mine': true,
  },
  {
    'seat_id': 's8',
    'business_name': 'Gone Ltd',
    'business_logo_path': null,
    'first_name': 'Al',
    'standing': 'member',
    'status': 'left',
    'joined_at': '2026-09-02T09:00:00Z',
    'is_mine': false,
  },
];

Map<String, Object?> comment(String id, String createdAt, {String? parentId}) => {
  'id': id,
  'parent_id': parentId,
  'body': 'Body $id',
  'created_at': createdAt,
  'edited_at': null,
  'is_question': true,
  'answered_at': '2026-12-05T10:00:00Z',
  'pinned': true,
  'is_vendor': false,
  'is_poolr': false,
  'deleted': false,
  'author_first_name': 'Aisha',
  'author_business_name': 'Bright Dental Ltd',
  'author_standing': 'long_standing',
  'likes': 3,
  'liked_by_me': true,
  'is_mine': true,
};

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

List<(String, String, Map<String, Object?>)> callsTo(FakePoolrApi api, String name) =>
    api.calls.where((c) => c.$2 == name).toList();

void main() {
  group('SupabasePoolsRepository', () {
    late FakePoolrApi api;
    late SupabasePoolsRepository repo;
    late List<Map<String, Object?>> pools;

    setUp(() {
      api = FakePoolrApi();
      repo = SupabasePoolsRepository(api, businessId: () => biz);
      pools = [myPoolRow()];
      api.onRpc('my_pools', (_) => pools);
      api.onRpc('pool_members', (_) => members);
      api.table('products', [
        {
          'id': 'prod1',
          'vendor_id': 'v_shieldbox',
          'summary': 'Backups for small teams',
          'term': 'fixed',
          'term_months': 12,
          'notice_days': 30,
          'price_after_minor': 2800,
          'start_at': 3,
        },
      ]);
      api.table('product_tiers', [
        {'product_id': 'prod1', 'seats': 3, 'price_minor': 2600},
        {'product_id': 'prod1', 'seats': 4, 'price_minor': 2400},
        {'product_id': 'prod1', 'seats': 5, 'price_minor': 2200},
      ]);
      api.table('pool_events', [
        {'id': 'e0', 'pool_id': 'p1', 'kind': 'seat_joined', 'seats_now': 4},
      ]);
    });

    test('watchMyPools reads my_pools, pool_members, products and tiers and maps every field', () async {
      final list = await repo.watchMyPools().first;

      expect(callsTo(api, 'my_pools').single.$3, {'p_business_id': biz});
      expect(callsTo(api, 'pool_members').single.$3, {'p_pool_id': 'p1'});
      expect(callsTo(api, 'products').single.$3, {
        'columns': [
          'id',
          'vendor_id',
          'summary',
          'term',
          'term_months',
          'notice_days',
          'price_after_minor',
          'start_at',
        ],
        'id': 'prod1',
      });
      expect(callsTo(api, 'product_tiers').single.$3, {
        'columns': ['product_id', 'seats', 'price_minor'],
        'product_id': 'prod1',
      });

      final p = list.single;
      expect(p.seatId, 's1');
      expect(p.seatStatus, SeatStatus.active);
      expect(p.priceNow, const Money(2400, 'GBP'));
      expect(p.shareSlug, 'shieldbox-kettle');
      expect(p.nextBillAt, DateTime.utc(2026, 12, 12));
      expect(p.endedAt, isNull);
      expect(p.pool.id, 'p1');
      expect(p.pool.number, 2);
      expect(p.pool.status, PoolStatus.live);
      expect(p.pool.startedBy, 'Sam, Kettle & Co');
      final d = p.pool.deal;
      expect(d.id, 'prod1');
      expect(d.vendor.id, 'v_shieldbox');
      expect(d.vendor.name, 'Shieldbox');
      expect(d.vendor.tagline, 'Backups for small teams');
      expect(d.vendor.grade, Grade.outstanding);
      expect(d.dealType, DealType.monthly);
      expect(d.normalPrice, const Money(4000, 'GBP'));
      expect(d.tierPrices, {3: const Money(2600, 'GBP'), 4: const Money(2400, 'GBP'), 5: const Money(2200, 'GBP')});
      expect(d.term.months, 12);
      expect(d.startAt, 3);
      expect(d.noticeDays, 30);
      expect(d.priceAfter, const Money(2800, 'GBP'));

      // Left seats are not shown; the earliest seat started the pool.
      expect(p.pool.members.map((m) => m.businessName), ['Kettle & Co', 'Bright Dental Ltd']);
      expect(p.pool.members.first.startedPool, isTrue);
      expect(p.pool.members.first.standing, Standing.trusted);
      expect(p.pool.members.last.isYou, isTrue);
      expect(p.pool.members.last.joinedAt, DateTime.utc(2026, 9, 3, 9));
    });

    test('seat statuses: notice is leaving; left is ended with its end date', () async {
      pools = [
        myPoolRow(seatStatus: 'notice', leavesAt: '2027-01-12T00:00:00Z'),
        myPoolRow(
          seatId: 's2',
          poolId: 'p2',
          seatStatus: 'left',
          poolStatus: 'ended',
          leavesAt: '2026-10-01T00:00:00Z',
        ),
        myPoolRow(seatId: 's3', poolId: 'p3', seatStatus: 'pledged', poolStatus: 'forming'),
      ];
      final list = await repo.watchMyPools().first;
      expect(list.map((p) => p.seatStatus), [SeatStatus.leaving, SeatStatus.ended, SeatStatus.pledged]);
      expect(list[0].endedAt, isNull);
      expect(list[1].endedAt, DateTime.utc(2026, 10));
      expect(list[1].isFinished, isTrue);
      expect(list[2].needsSharing, isTrue);
      // One read of the product for the three seats.
      expect(callsTo(api, 'products'), hasLength(1));
    });

    test('product not readable: tiers come from price_now and next_tier', () async {
      api.table('products', []);
      api.table('product_tiers', []);
      final d = (await repo.watchMyPools().first).single.pool.deal;
      expect(d.tierPrices, {4: const Money(2400, 'GBP'), 5: const Money(2200, 'GBP')});
      expect(d.term.isRolling, isTrue);
      expect(d.vendor.tagline, 'Shieldbox Backup');
    });

    test('a pool_events row re-fetches My Pools; a comment event does not', () async {
      final seen = <List<MyPool>>[];
      final sub = repo.watchMyPools().listen(seen.add);
      await settle();
      expect(seen, hasLength(1));
      expect(callsTo(api, 'pool_events').single.$3, {'pool_id': 'p1'});

      api.table('pool_events', [
        {'id': 'e0', 'pool_id': 'p1', 'kind': 'seat_joined', 'seats_now': 4},
        {'id': 'e1', 'pool_id': 'p1', 'kind': 'comment', 'seats_now': 4},
      ]);
      await settle();
      expect(seen, hasLength(1));

      pools = [myPoolRow(seatsNow: 5)];
      api.table('pool_events', [
        {'id': 'e0', 'pool_id': 'p1', 'kind': 'seat_joined', 'seats_now': 4},
        {'id': 'e1', 'pool_id': 'p1', 'kind': 'comment', 'seats_now': 4},
        {'id': 'e2', 'pool_id': 'p1', 'kind': 'seat_joined', 'seats_now': 5},
      ]);
      await settle();
      expect(seen, hasLength(2));
      expect(callsTo(api, 'my_pools'), hasLength(2));
      await sub.cancel();
    });

    test('my_pools_summary maps totals and the next payment', () async {
      api.onRpc(
        'my_pools_summary',
        (_) => {
          'currency': 'GBP',
          'monthly_total_minor': 10000,
          'saved_this_year_minor': 41200,
          'next_payment': {
            'amount_minor': 2400,
            'due_at': '2026-12-12T00:00:00Z',
            'product_name': 'Backup',
            'vendor_name': 'Shieldbox',
          },
        },
      );
      final s = await repo.summary();
      expect(callsTo(api, 'my_pools_summary').single.$3, {'p_business_id': biz});
      expect(s.monthlyTotal, const Money(10000, 'GBP'));
      expect(s.savedThisYear, const Money(41200, 'GBP'));
      expect(s.nextPayment!.amount, const Money(2400, 'GBP'));
      expect(s.nextPayment!.vendorName, 'Shieldbox');
      expect(s.nextPayment!.dueAt, DateTime.utc(2026, 12, 12));

      api.onRpc(
        'my_pools_summary',
        (_) => {'currency': 'GBP', 'monthly_total_minor': 0, 'saved_this_year_minor': 0, 'next_payment': null},
      );
      expect((await repo.summary()).nextPayment, isNull);
    });

    test('myPool finds one pool from my_pools', () async {
      final p = await repo.myPool('p1');
      expect(p.seatId, 's1');
      expect(() => repo.myPool('nope'), throwsStateError);
    });

    test('pool_payments lists paid charges', () async {
      api.onRpc(
        'pool_payments',
        (_) => [
          {
            'charge_id': 'ch2',
            'kind': 'pool_period',
            'period_start': '2026-12-12T00:00:00Z',
            'period_end': '2027-01-12T00:00:00Z',
            'amount_minor': 2400,
            'currency': 'GBP',
            'status': 'pending',
            'invoice_number': null,
            'paid_at': null,
            'created_at': '2026-12-06T00:00:00Z',
          },
          {
            'charge_id': 'ch1',
            'kind': 'pool_period',
            'period_start': '2026-11-12T00:00:00Z',
            'period_end': '2026-12-12T00:00:00Z',
            'amount_minor': 2400,
            'currency': 'GBP',
            'status': 'paid',
            'invoice_number': 'INV-0042',
            'paid_at': '2026-11-12T08:00:00Z',
            'created_at': '2026-11-12T00:00:00Z',
          },
        ],
      );
      final list = await repo.payments('s1');
      expect(callsTo(api, 'pool_payments').single.$3, {'p_seat_id': 's1'});
      expect(list, hasLength(1));
      expect(list.single.chargeId, 'ch1');
      expect(list.single.amount, const Money(2400, 'GBP'));
      expect(list.single.paidAt, DateTime.utc(2026, 11, 12, 8));
      expect(list.single.invoiceNumber, 'INV-0042');
    });

    Map<String, Object?> joined(Map<String, Object?> _) => {
      'seat_id': 's5',
      'pool_id': 'p5',
      'pool_number': 4,
      'status': 'active',
      'seats_now': 3,
      'start_at': 3,
      'seats_to_start': 0,
      'price_now_minor': 2600,
      'kicked_off': true,
    };

    test('join calls join_pool with every p_* param and maps the result', () async {
      api.onRpc('join_pool', joined);
      final r = await repo.join(dealId: 'prod1', poolId: 'p5', paymentMethodId: 'pm1');
      expect(callsTo(api, 'join_pool').single.$3, {
        'p_product_id': 'prod1',
        'p_business_id': biz,
        'p_payment_method_id': 'pm1',
        'p_pool_id': 'p5',
        'p_accept_terms': true,
      });
      expect(r.poolId, 'p5');
      expect(r.seatsNow, 3);
      expect(r.kickedOff, isTrue);

      await repo.join(dealId: 'prod1', paymentMethodId: 'pm1');
      expect(callsTo(api, 'join_pool').last.$3.containsKey('p_pool_id'), isFalse);
    });

    test('joinByLink calls join_by_link', () async {
      api.onRpc('join_by_link', joined);
      final r = await repo.joinByLink(shareSlug: 'x7Kp', paymentMethodId: 'pm1');
      expect(callsTo(api, 'join_by_link').single.$3, {
        'p_share_slug': 'x7Kp',
        'p_business_id': biz,
        'p_payment_method_id': 'pm1',
        'p_accept_terms': true,
      });
      expect(r.poolId, 'p5');
    });

    test('join refusals arrive with their contract code', () async {
      api.failRpc('join_pool', 'POOL_FULL');
      await expectLater(
        repo.join(dealId: 'prod1', paymentMethodId: 'pm1'),
        throwsA(isA<PoolrRpcException>().having((e) => e.code, 'code', 'POOL_FULL')),
      );
    });

    test('seat actions send p_seat_id and refresh My Pools', () async {
      for (final name in ['cancel_pledge', 'give_notice', 'withdraw_notice', 'confirm_received']) {
        api.onRpc(name, (_) => {'ok': true});
      }
      final seen = <List<MyPool>>[];
      final sub = repo.watchMyPools().listen(seen.add);
      await settle();

      pools = [myPoolRow(seatStatus: 'notice')];
      await repo.giveNotice('s1');
      await settle();
      expect(callsTo(api, 'give_notice').single.$3, {'p_seat_id': 's1'});
      expect(seen.last.single.seatStatus, SeatStatus.leaving);

      await repo.withdrawNotice('s1');
      expect(callsTo(api, 'withdraw_notice').single.$3, {'p_seat_id': 's1'});

      pools = [];
      await repo.cancelPledge('s1');
      await settle();
      expect(callsTo(api, 'cancel_pledge').single.$3, {'p_seat_id': 's1'});
      expect(seen.last, isEmpty);

      await repo.confirmReceived('s1');
      expect(callsTo(api, 'confirm_received').single.$3, {'p_seat_id': 's1'});
      await sub.cancel();
    });

    test('give_notice COMMITTED is passed on by code', () async {
      api.failRpc('give_notice', 'COMMITTED');
      await expectLater(
        repo.giveNotice('s1'),
        throwsA(isA<PoolrRpcException>().having((e) => e.code, 'code', 'COMMITTED')),
      );
    });

    test('inviteByEmail calls invite_to_pool', () async {
      api.onRpc('invite_to_pool', (_) => {'ok': true});
      await repo.inviteByEmail('p1', 'hello@example.com');
      expect(callsTo(api, 'invite_to_pool').single.$3, {'p_pool_id': 'p1', 'p_email': 'hello@example.com'});
    });

    test('pool_outlook maps the leaver and the price steps', () async {
      api.onRpc(
        'pool_outlook',
        (_) => {
          'leaver': {'business_name': 'Kettle & Co', 'leaves_at': '2027-01-12T00:00:00Z'},
          'price_now_minor': 2400,
          'protected_until': '2027-02-12T00:00:00Z',
          'guarantee_until': '2027-04-12T00:00:00Z',
          'price_after_minor': 2800,
          'waiting_count': 6,
          'currency': 'GBP',
        },
      );
      final o = await repo.outlook('p1');
      expect(callsTo(api, 'pool_outlook').single.$3, {'p_pool_id': 'p1'});
      expect(o.leaver!.businessName, 'Kettle & Co');
      expect(o.leaver!.leavesAt, DateTime.utc(2027, 1, 12));
      expect(o.priceNow, const Money(2400, 'GBP'));
      expect(o.protectedUntil, DateTime.utc(2027, 2, 12));
      expect(o.guaranteeUntil, DateTime.utc(2027, 4, 12));
      expect(o.priceAfter, const Money(2800, 'GBP'));
      expect(o.waitingCount, 6);
      expect(o.guaranteeMonths, 2);

      api.onRpc(
        'pool_outlook',
        (_) => {
          'leaver': null,
          'price_now_minor': 2400,
          'protected_until': null,
          'guarantee_until': null,
          'price_after_minor': null,
          'waiting_count': 0,
          'currency': 'GBP',
        },
      );
      final none = await repo.outlook('p1');
      expect(none.leaver, isNull);
      expect(none.priceAfter, isNull);
    });

    test('leave_quote maps notice, dates and the last month', () async {
      api.onRpc(
        'leave_quote',
        (_) => {
          'type': 'committed',
          'notice_days': 30,
          'leaves_at': '2027-01-12T00:00:00Z',
          'last_month_minor': 4000,
          'extra_minor': 1600,
          'currency': 'GBP',
          'committed_until': '2027-09-01T00:00:00Z',
          'replacement_waiting': false,
          'explanation': 'x',
        },
      );
      final q = await repo.leaveQuote('s1');
      expect(callsTo(api, 'leave_quote').single.$3, {'p_seat_id': 's1'});
      expect(q.noticeDays, 30);
      expect(q.leavesAt, DateTime.utc(2027, 1, 12));
      expect(q.lastMonth, const Money(4000, 'GBP'));
      expect(q.normalPrice, const Money(4000, 'GBP'));
      expect(q.committedUntil, DateTime.utc(2027, 9));
      expect(q.isCommitted, isTrue);
    });
  });

  group('SupabaseCommentsRepository', () {
    late FakePoolrApi api;
    late SupabaseCommentsRepository repo;
    late List<Map<String, Object?>> newest;

    setUp(() {
      api = FakePoolrApi();
      repo = SupabaseCommentsRepository(api);
      newest = [comment('c2', '2026-12-05T10:00:00Z', parentId: 'c1'), comment('c1', '2026-12-04T18:00:00Z')];
      api.onRpc('pool_comments', (_) => {'vendor_reply_hours': 20, 'comments': newest});
      api.table('pool_events', []);
    });

    test('watch reads pool_comments and maps every field', () async {
      final t = await repo.watch('p1').first;
      expect(callsTo(api, 'pool_comments').single.$3, {'p_pool_id': 'p1', 'p_limit': 100});
      expect(t.vendorReplyHours, 20);
      expect(t.comments.map((c) => c.id), ['c2', 'c1']);
      final c = t.comments.last;
      expect(c.parentId, isNull);
      expect(t.comments.first.parentId, 'c1');
      expect(c.body, 'Body c1');
      expect(c.createdAt, DateTime.utc(2026, 12, 4, 18));
      expect(c.authorFirstName, 'Aisha');
      expect(c.authorBusinessName, 'Bright Dental Ltd');
      expect(c.authorLabel, 'Aisha · Bright Dental');
      expect(c.authorStanding, Standing.longStanding);
      expect(c.isQuestion, isTrue);
      expect(c.answeredAt, DateTime.utc(2026, 12, 5, 10));
      expect(c.pinned, isTrue);
      expect(c.isVendor, isFalse);
      expect(c.isPoolr, isFalse);
      expect(c.deleted, isFalse);
      expect(c.likes, 3);
      expect(c.likedByMe, isTrue);
      expect(c.isMine, isTrue);
    });

    test('pages back with p_before until a short page', () async {
      repo = SupabaseCommentsRepository(api, pageSize: 2);
      api.onRpc('pool_comments', (args) {
        if (args['p_before'] == null) return {'vendor_reply_hours': null, 'comments': newest};
        return {
          'vendor_reply_hours': null,
          'comments': [comment('c0', '2026-12-01T09:00:00Z')],
        };
      });
      final t = await repo.watch('p1').first;
      final calls = callsTo(api, 'pool_comments');
      expect(calls, hasLength(2));
      expect(calls[1].$3, {'p_pool_id': 'p1', 'p_before': '2026-12-04T18:00:00.000Z', 'p_limit': 2});
      expect(t.comments.map((c) => c.id), ['c2', 'c1', 'c0']);
      expect(t.vendorReplyHours, isNull);
    });

    test('post sends every p_* param and re-fetches the thread', () async {
      api.onRpc('post_comment', (_) => {'comment_id': 'c3'});
      final seen = <PoolComments>[];
      final sub = repo.watch('p1').listen(seen.add);
      await settle();

      newest = [comment('c3', '2026-12-06T09:00:00Z'), ...newest];
      await repo.post('p1', 'Anyone set up payroll yet?', isQuestion: true);
      await settle();
      expect(callsTo(api, 'post_comment').single.$3, {
        'p_pool_id': 'p1',
        'p_body': 'Anyone set up payroll yet?',
        'p_is_question': true,
      });
      expect(seen.last.comments.map((c) => c.id), ['c3', 'c2', 'c1']);

      await repo.post('p1', 'Yes', parentId: 'c3');
      expect(callsTo(api, 'post_comment').last.$3, {
        'p_pool_id': 'p1',
        'p_body': 'Yes',
        'p_parent_id': 'c3',
        'p_is_question': false,
      });
      await sub.cancel();
    });

    test('post refusals become CommentException by code', () async {
      api.failRpc('post_comment', 'COMMENT_HAS_PAYMENT_DETAILS', hint: 'Remove card numbers');
      await expectLater(
        repo.post('p1', 'my card 4242'),
        throwsA(isA<CommentException>().having((e) => e.code, 'code', CommentException.hasPaymentDetails)),
      );
      api.failRpc('post_comment', 'RATE_LIMITED');
      await expectLater(
        repo.post('p1', 'again'),
        throwsA(isA<CommentException>().having((e) => e.code, 'code', CommentException.rateLimited)),
      );
      api.failRpc('post_comment', 'NOT_FOUND');
      await expectLater(
        repo.post('p1', 'x'),
        throwsA(isA<PoolrRpcException>().having((e) => e.code, 'code', 'NOT_FOUND')),
      );
    });

    test('setLiked calls like_comment and shows the returned count', () async {
      api.onRpc('like_comment', (_) => {'likes': 2});
      final seen = <PoolComments>[];
      final sub = repo.watch('p1').listen(seen.add);
      await settle();
      await repo.setLiked('p1', 'c1', liked: false);
      await settle();
      expect(callsTo(api, 'like_comment').single.$3, {'p_comment_id': 'c1', 'p_like': false});
      final c1 = seen.last.comments.firstWhere((c) => c.id == 'c1');
      expect(c1.likes, 2);
      expect(c1.likedByMe, isFalse);
      await sub.cancel();
    });

    test('a comment pool_event re-fetches the newest page; other kinds do not', () async {
      api.table('pool_events', [
        {'id': 'e0', 'pool_id': 'p1', 'kind': 'comment', 'seats_now': 4},
      ]);
      final seen = <PoolComments>[];
      final sub = repo.watch('p1').listen(seen.add);
      await settle();
      expect(callsTo(api, 'pool_events').single.$3, {'pool_id': 'p1'});
      expect(callsTo(api, 'pool_comments'), hasLength(1));

      api.table('pool_events', [
        {'id': 'e0', 'pool_id': 'p1', 'kind': 'comment', 'seats_now': 4},
        {'id': 'e1', 'pool_id': 'p1', 'kind': 'seat_joined', 'seats_now': 5},
      ]);
      await settle();
      expect(callsTo(api, 'pool_comments'), hasLength(1));

      newest = [comment('c9', '2026-12-06T12:00:00Z'), ...newest];
      api.table('pool_events', [
        {'id': 'e0', 'pool_id': 'p1', 'kind': 'comment', 'seats_now': 4},
        {'id': 'e1', 'pool_id': 'p1', 'kind': 'seat_joined', 'seats_now': 5},
        {'id': 'e2', 'pool_id': 'p1', 'kind': 'comment', 'seats_now': 5},
      ]);
      await settle();
      expect(callsTo(api, 'pool_comments'), hasLength(2));
      expect(seen.last.comments.first.id, 'c9');
      await sub.cancel();
    });

    test('edit and delete send the comment id', () async {
      api.onRpc('edit_comment', (_) => {'ok': true});
      api.onRpc('delete_comment', (_) => {'ok': true});
      await repo.edit('p1', 'c1', 'Fixed typo');
      expect(callsTo(api, 'edit_comment').single.$3, {'p_comment_id': 'c1', 'p_body': 'Fixed typo'});
      await repo.delete('p1', 'c1');
      expect(callsTo(api, 'delete_comment').single.$3, {'p_comment_id': 'c1'});

      api.failRpc('edit_comment', 'COMMENT_HAS_PAYMENT_DETAILS');
      await expectLater(repo.edit('p1', 'c1', '12-34-56 12345678'), throwsA(isA<CommentException>()));
    });

    test('the watch ends cleanly when cancelled', () async {
      final sub = repo.watch('p1').listen((_) {});
      await settle();
      await sub.cancel();
      // A later event for a closed thread does nothing.
      api.table('pool_events', [
        {'id': 'e5', 'pool_id': 'p1', 'kind': 'comment', 'seats_now': 4},
      ]);
      await settle();
      expect(callsTo(api, 'pool_comments'), hasLength(1));
    });
  });

  group('screens on the Supabase repositories', () {
    late FakePoolrApi api;

    setUp(() {
      api = FakePoolrApi();
      api.onRpc('my_pools', (_) => [myPoolRow()]);
      api.onRpc('pool_members', (_) => members);
      api.onRpc(
        'my_pools_summary',
        (_) => {'currency': 'GBP', 'monthly_total_minor': 2400, 'saved_this_year_minor': 41200, 'next_payment': null},
      );
      api.onRpc(
        'pool_outlook',
        (_) => {
          'leaver': null,
          'price_now_minor': 2400,
          'protected_until': null,
          'guarantee_until': null,
          'price_after_minor': null,
          'waiting_count': 0,
          'currency': 'GBP',
        },
      );
      api.onRpc('pool_payments', (_) => <Object?>[]);
      api.onRpc(
        'pool_comments',
        (_) => {
          'vendor_reply_hours': 20,
          'comments': [comment('c1', '2026-12-04T18:00:00Z')],
        },
      );
      api.table('pool_events', []);
    });

    List<Override> overrides() => [
      poolsRepositoryProvider.overrideWith((ref) => SupabasePoolsRepository(api, businessId: () => biz)),
      commentsRepositoryProvider.overrideWith((ref) => SupabaseCommentsRepository(api)),
    ];

    testWidgets('My Pools and the pool page render from the contract shapes', (tester) async {
      final app = await pumpMemberApp(tester, user: aisha, location: '/pools', overrides: overrides());
      expect(find.text('Shieldbox'), findsWidgets);
      expect(find.text('£24/month · 2 businesses'), findsOneWidget);
      await app.go('/pools/p1');
      expect(find.text('Started by Sam, Kettle & Co'), findsOneWidget);
      expect(find.text('Kettle & Co'), findsOneWidget);
      expect(find.text('Bright Dental Ltd'), findsOneWidget);
      expect(find.text('Body c1'), findsOneWidget);
      expect(find.text('Gone Ltd'), findsNothing);
    });
  });
}
