import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/l10n/gen/app_localizations_en.dart';
import 'package:poolr_member/src/data/feed/inbox_mapper.dart';
import 'package:poolr_member/src/data/feed/supabase_inbox_repository.dart';
import 'package:poolr_member/src/data/feed/supabase_notification_prefs_repository.dart';
import 'package:poolr_member/src/data/feed/supabase_push_tokens.dart';
import 'package:poolr_member/src/data/feed/supabase_resources_repository.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

const _biz = '11111111-1111-1111-1111-111111111111';
const _uid = '22222222-2222-2222-2222-222222222222';

Map<String, Object?> _card({
  String id = 'p1',
  String kind = 'freebie',
  String at = '2026-12-06T09:00:00Z',
  bool sponsored = false,
  String? image,
}) => {
  'id': id,
  'kind': kind,
  'title': 'Free VAT-ready invoice templates',
  'body': 'Ten templates.',
  'link': 'https://example.com/vat',
  'image_path': image,
  'event_at': null,
  'town': null,
  'read_minutes': null,
  'at': at,
  'is_sponsored': sponsored,
  'author_name': 'Ledgerly',
  'vendor_id': 'v1',
  'category_id': 'c1',
  'going': 0,
  'i_am_going': false,
};

void main() {
  late FakePoolrApi api;
  setUp(() => api = FakePoolrApi());

  group('SupabaseResourcesRepository', () {
    test('feed sends every param and maps every card field', () async {
      api.onRpc(
        'resources_feed',
        (_) => [
          _card(),
          {
            'id': 'e1',
            'kind': 'event',
            'title': 'Leeds business meetup',
            'body': 'Meet other businesses.',
            'link': null,
            'image_path': null,
            'event_at': '2026-12-10T18:00:00Z',
            'town': 'Leeds',
            'read_minutes': null,
            'at': '2026-12-03T09:00:00Z',
            'is_sponsored': false,
            'author_name': 'Poolr',
            'vendor_id': null,
            'category_id': null,
            'going': 23,
            'i_am_going': true,
          },
          {..._card(id: 'g1', kind: 'guide'), 'read_minutes': 5},
        ],
      );
      final repo = SupabaseResourcesRepository(api);
      final before = DateTime.utc(2026, 12, 7, 10);
      final cards = await repo.feed(_biz, filter: ResourceFilter.events, before: before, limit: 20);

      final (kind, name, args) = api.calls.single;
      expect((kind, name), ('rpc', 'resources_feed'));
      expect(args, {
        'p_business_id': _biz,
        'p_filter': 'events',
        'p_before': '2026-12-07T10:00:00.000Z',
        'p_limit': 20,
      });

      final f = cards[0];
      expect(f.id, 'p1');
      expect(f.kind, ResourceKind.freebie);
      expect(f.title, 'Free VAT-ready invoice templates');
      expect(f.body, 'Ten templates.');
      expect(f.link, 'https://example.com/vat');
      expect(f.at, DateTime.utc(2026, 12, 6, 9));
      expect(f.authorName, 'Ledgerly');
      expect(f.vendorId, 'v1');
      expect(f.categoryId, 'c1');
      expect(f.isSponsored, isFalse);
      expect(f.imagePath, isNull);

      final e = cards[1];
      expect(e.kind, ResourceKind.event);
      expect(e.eventAt, DateTime.utc(2026, 12, 10, 18));
      expect(e.town, 'Leeds');
      expect(e.going, 23);
      expect(e.iAmGoing, isTrue);

      expect(cards[2].readMinutes, 5);
    });

    test('first page sends p_before null; limit is capped at 50', () async {
      api.onRpc('resources_feed', (_) => <Object?>[]);
      await SupabaseResourcesRepository(api).feed(_biz, limit: 80);
      expect(api.calls.single.$3, {'p_business_id': _biz, 'p_filter': 'for_you', 'p_before': null, 'p_limit': 50});
    });

    test('unknown kinds and broken rows are skipped', () async {
      api.onRpc(
        'resources_feed',
        (_) => [
          _card(kind: 'mystery'),
          {'id': 'x'},
          _card(id: 'ok'),
        ],
      );
      final cards = await SupabaseResourcesRepository(api).feed(_biz);
      expect(cards.map((c) => c.id), ['ok']);
    });

    test('images become short-lived signed links from the right bucket', () async {
      api.onRpc(
        'resources_feed',
        (_) => [
          _card(id: 's1', kind: 'sponsored', sponsored: true, image: '$_uid/advert.png'),
          _card(id: 'v9', kind: 'new_vendor', image: 'vendor/v9/logo.png'),
          _card(id: 'bad', image: '../secret.png'),
        ],
      );
      final cards = await SupabaseResourcesRepository(api).feed(_biz);
      expect(cards[0].isSponsored, isTrue);
      expect(cards[0].imagePath, 'https://fake.local/resource-images/$_uid/advert.png?expires=900');
      expect(cards[1].kind, ResourceKind.newVendor);
      expect(cards[1].imagePath, 'https://fake.local/logos/vendor/v9/logo.png?expires=900');
      expect(cards[2].imagePath, isNull);
    });

    test('rsvp sends p_post_id and p_going and returns the count', () async {
      api.onRpc('rsvp_event', (_) => {'going': 24});
      final repo = SupabaseResourcesRepository(api);
      expect(await repo.rsvp('e1', going: true), 24);
      expect(api.calls.single.$2, 'rsvp_event');
      expect(api.calls.single.$3, {'p_post_id': 'e1', 'p_going': true});
      await repo.rsvp('e1', going: false);
      expect(api.calls.last.$3, {'p_post_id': 'e1', 'p_going': false});
    });

    test('rsvp errors reach the screen as the contract code', () async {
      api.failRpc('rsvp_event', 'NOT_FOUND');
      await expectLater(
        SupabaseResourcesRepository(api).rsvp('e1', going: true),
        throwsA(isA<PoolrRpcException>().having((e) => e.code, 'code', 'NOT_FOUND')),
      );
    });

    test('communityStats maps money, counts and top category', () async {
      api.onRpc(
        'community_stats',
        (_) => {
          'town': 'Leeds',
          'sector': 'healthcare',
          'currency': 'GBP',
          'saved_this_year_minor': 4130000,
          'businesses_pooling': 64,
          'you_saved_minor': 41800,
          'top_category': {'name': 'Payroll', 'forming_pools': 3},
        },
      );
      final s = await SupabaseResourcesRepository(api).communityStats(_biz);
      expect(api.calls.single.$2, 'community_stats');
      expect(api.calls.single.$3, {'p_business_id': _biz});
      expect(s.town, 'Leeds');
      expect(s.sector, 'healthcare');
      expect(s.savedThisYear, const Money(4130000, 'GBP'));
      expect(s.businessesPooling, 64);
      expect(s.youSaved, const Money(41800, 'GBP'));
      expect(s.topCategory?.name, 'Payroll');
      expect(s.topCategory?.formingPools, 3);
    });

    test('communityStats keeps group totals null below the group minimum', () async {
      api.onRpc(
        'community_stats',
        (_) => {
          'town': 'Leeds',
          'sector': null,
          'currency': 'EUR',
          'saved_this_year_minor': null,
          'businesses_pooling': null,
          'you_saved_minor': 0,
          'top_category': null,
        },
      );
      final s = await SupabaseResourcesRepository(api).communityStats(_biz);
      expect(s.savedThisYear, isNull);
      expect(s.businessesPooling, isNull);
      expect(s.sector, isNull);
      expect(s.youSaved, const Money(0, 'EUR'));
      expect(s.topCategory, isNull);
    });
  });

  group('SupabaseInboxRepository', () {
    final l10n = AppLocalizationsEn();

    Map<String, Object?> row(
      String id,
      String kind, {
      String category = 'pools',
      String at = '2026-12-06T09:00:00Z',
      Map<String, Object?> payload = const {},
      bool needsAction = false,
      String? businessId = _biz,
      String? vendorId,
    }) => {
      'id': id,
      'user_id': _uid,
      'kind': kind,
      'category': category,
      'business_id': businessId,
      'vendor_id': vendorId,
      'payload': payload,
      'needs_action': needsAction,
      'read_at': null,
      'created_at': at,
    };

    test('streams own rows, newest first, with copy from kind + payload', () async {
      api.table('notifications', [
        row('n1', 'card.expiring', category: 'money', needsAction: true, at: '2026-12-06T09:00:00Z'),
        row('n2', 'pool.kicked_off', payload: {'pool_id': 'pool1', 'price_minor': 2400}, at: '2026-12-06T17:00:00Z'),
        {...row('other', 'pool.kicked_off'), 'user_id': 'someone-else'},
      ]);
      final repo = SupabaseInboxRepository(api, userId: () => _uid, l10n: () => l10n);
      final items = await repo.watchItems().first;

      final (kind, name, args) = api.calls.single;
      expect((kind, name), ('stream', 'notifications'));
      expect(args, {'user_id': _uid});

      expect(items.map((i) => i.id), ['n2', 'n1']);
      expect(items[0].kind, InboxKind.memberJoined);
      expect(items[0].title, 'Your pool has started');
      expect(items[0].detail, 'Enough businesses joined. Your deal is now live');
      expect(items[0].subjectId, 'pool1');
      expect(items[0].needsAction, isFalse);
      expect(items[0].at, DateTime.utc(2026, 12, 6, 17));
      expect(items[1].kind, InboxKind.cardExpiring);
      expect(items[1].title, 'Your card expires soon');
      expect(items[1].needsAction, isTrue);
    });

    test('new rows arrive live', () async {
      api.table('notifications', []);
      final repo = SupabaseInboxRepository(api, userId: () => _uid, l10n: () => l10n);
      final next = repo.watchItems().skip(1).first;
      await Future<void>.delayed(Duration.zero);
      api.table('notifications', [
        row('n9', 'dispute.vendor_replied', payload: {'dispute_id': 'd1'}, needsAction: true),
      ]);
      final items = await next;
      expect(items.single.kind, InboxKind.disputeUpdate);
      expect(items.single.subjectId, 'd1');
    });

    test('maps every kind the Inbox shows', () {
      InboxItem? m(String kind, {Map<String, Object?> payload = const {}, String? vendorId}) =>
          inboxItemFromRow(row('x', kind, payload: payload, vendorId: vendorId), l10n);

      expect(m('charge.failed')?.kind, InboxKind.cardExpiring);
      expect(m('charge.failed')?.title, "Your payment didn't go through");
      expect(m('charge.needs_action')?.title, 'Confirm your payment');
      expect(m('seat.removed_non_payment', payload: {'pool_id': 'p'})?.subjectId, 'p');
      expect(m('charge.succeeded')?.kind, InboxKind.paymentReminder);
      expect(m('pool.member_joined')?.kind, InboxKind.memberJoined);
      expect(m('seat.offered')?.title, 'A seat is free');
      final drop = m('pool.price_changed', payload: {'pool_id': 'p', 'from_minor': 3000, 'to_minor': 2400});
      expect(drop?.kind, InboxKind.priceDrop);
      expect(drop?.title, 'Your pool price dropped');
      expect(drop?.detail, 'From your next bill');
      final rise = m('pool.price_changed', payload: {'from_minor': 2400, 'to_minor': 3000});
      expect(rise?.kind, InboxKind.paymentReminder);
      expect(rise?.title, 'Your pool price changed');
      expect(m('pool.comment', payload: {'pool_id': 'p'})?.kind, InboxKind.comment);
      final report = m('inspection.published', vendorId: 'v_payflow');
      expect(report?.kind, InboxKind.report);
      expect(report?.subjectId, 'v_payflow');
      expect(m('dispute.escalated')?.title, 'Poolr is looking at your case');
      expect(m('dispute.decided')?.title, 'Your case has been decided');
      expect(m('dispute.settled')?.title, 'Your case is settled');
    });

    test('unknown kinds, vendor and staff rows are skipped safely', () {
      expect(inboxItemFromRow(row('a', 'something.new'), l10n), isNull);
      expect(inboxItemFromRow(row('b', 'payout.scheduled', category: 'vendor'), l10n), isNull);
      expect(inboxItemFromRow(row('c', 'staff.ai_failed', category: 'staff'), l10n), isNull);
      // The vendor team's copy of a dispute update.
      expect(inboxItemFromRow(row('d', 'dispute.decided', businessId: null, vendorId: 'v1'), l10n), isNull);
      expect(inboxItemFromRow({'kind': 'charge.failed'}, l10n), isNull);
      // Payload as a JSON string still works.
      expect(
        inboxItemFromRow(row('e', 'pool.comment', payload: const {})..['payload'] = '{"pool_id":"p"}', l10n)?.subjectId,
        'p',
      );
    });

    test('markRead sends p_ids (null = all) and returns the count', () async {
      api.onRpc('mark_notifications_read', (_) => {'count': 2});
      final repo = SupabaseInboxRepository(api, userId: () => _uid, l10n: () => l10n);
      expect(await repo.markRead(['n1', 'n2']), 2);
      expect(api.calls.last.$2, 'mark_notifications_read');
      expect(api.calls.last.$3, {
        'p_ids': ['n1', 'n2'],
      });
      await repo.markRead();
      expect(api.calls.last.$3, {'p_ids': null});
    });
  });

  group('SupabaseNotificationPrefsRepository', () {
    test('reads named columns of notification_prefs', () async {
      api.table('notification_prefs', [
        {'user_id': _uid, 'kind': 'pool.comment', 'push': false, 'email': false},
        {'user_id': _uid, 'kind': 'pool.kicked_off', 'push': true, 'email': false},
      ]);
      final prefs = await SupabaseNotificationPrefsRepository(api).prefs();
      expect(api.calls.single.$1, 'select');
      expect(api.calls.single.$2, 'notification_prefs');
      expect(api.calls.single.$3, {
        'columns': ['kind', 'push', 'email'],
      });
      expect(prefs, const [
        NotificationPref(kind: 'pool.comment', push: false, email: false),
        NotificationPref(kind: 'pool.kicked_off', push: true, email: false),
      ]);
    });

    test('setPref sends p_kind, p_push and p_email', () async {
      api.onRpc('set_notification_pref', (_) => {'ok': true});
      await SupabaseNotificationPrefsRepository(api).setPref('pool.comment', push: false, email: true);
      expect(api.calls.single.$2, 'set_notification_pref');
      expect(api.calls.single.$3, {'p_kind': 'pool.comment', 'p_push': false, 'p_email': true});
    });

    test('WRONG_STATE becomes NotificationPrefException', () async {
      api.failRpc('set_notification_pref', 'WRONG_STATE');
      await expectLater(
        SupabaseNotificationPrefsRepository(api).setPref('charge.failed', push: false, email: false),
        throwsA(isA<NotificationPrefException>().having((e) => e.code, 'code', NotificationPrefException.wrongState)),
      );
    });
  });

  group('SupabasePushTokens', () {
    test('register and remove send the contract params', () async {
      api
        ..onRpc('register_push_token', (_) => {'ok': true})
        ..onRpc('remove_push_token', (_) => {'ok': true});
      final tokens = SupabasePushTokens(api);
      await tokens.register('tok', PushPlatform.android);
      await tokens.remove('tok');
      expect(api.calls.map((c) => c.$2), ['register_push_token', 'remove_push_token']);
      expect(api.calls[0].$3, {'p_token': 'tok', 'p_platform': 'android'});
      expect(api.calls[1].$3, {'p_token': 'tok'});
    });
  });
}
