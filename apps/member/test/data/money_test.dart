import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/data/money/money_mapper.dart';
import 'package:poolr_member/src/data/money/supabase_billing_repository.dart';
import 'package:poolr_member/src/data/money/supabase_card_setup_repository.dart';
import 'package:poolr_member/src/data/money/supabase_payment_methods_repository.dart';
import 'package:poolr_member/src/data/money/supabase_wallet_repository.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

const biz = 'b-bright';

/// `payment_methods` rows: brand, last 4, expiry and default only.
List<Map<String, Object?>> cardRows() => [
  {
    'id': 'pm-mc',
    'business_id': biz,
    'brand': 'mastercard',
    'last4': '8810',
    'exp_month': 2,
    'exp_year': 2027,
    'is_default': false,
    'removed_at': null,
  },
  {
    'id': 'pm-visa',
    'business_id': biz,
    'brand': 'visa',
    'last4': '4242',
    'exp_month': 8,
    'exp_year': 2028,
    'is_default': true,
    'removed_at': null,
  },
  {
    'id': 'pm-old',
    'business_id': biz,
    'brand': 'amex',
    'last4': '0005',
    'exp_month': 1,
    'exp_year': 2026,
    'is_default': false,
    'removed_at': '2026-11-01T10:00:00Z',
  },
  {
    'id': 'pm-other',
    'business_id': 'b-other',
    'brand': 'visa',
    'last4': '1111',
    'exp_month': 1,
    'exp_year': 2030,
    'is_default': true,
    'removed_at': null,
  },
];

List<Map<String, Object?>> seatRows() => [
  {'id': 's-shield', 'business_id': biz, 'payment_method_id': 'pm-visa', 'status': 'active'},
  {'id': 's-pay', 'business_id': biz, 'payment_method_id': 'pm-visa', 'status': 'pledged'},
  {'id': 's-clear', 'business_id': biz, 'payment_method_id': 'pm-visa', 'status': 'notice'},
  {'id': 's-gone', 'business_id': biz, 'payment_method_id': 'pm-mc', 'status': 'left'},
];

/// `my_pools` (open seats only), shaped as the contract's Returns column.
List<Map<String, Object?>> myPools() => [
  {
    'seat_id': 's-shield',
    'seat_status': 'active',
    'pool_id': 'p-1',
    'pool_number': 2,
    'pool_status': 'live',
    'share_slug': 'abc',
    'product_id': 'pr-1',
    'product_name': 'Shieldbox',
    'deal_type': 'monthly',
    'vendor_name': 'Shieldbox Ltd',
    'vendor_logo_path': null,
    'grade': 'good',
    'seats_now': 4,
    'start_at': 3,
    'price_now_minor': 2400,
    'next_tier': null,
    'normal_price_minor': 4000,
    'currency': 'GBP',
    'next_bill_at': '2026-12-12T09:00:00Z',
    'leaves_at': null,
    'committed_until': null,
  },
  {
    'seat_id': 's-clear',
    'seat_status': 'notice',
    'product_name': 'Clearcall',
    'vendor_name': 'Clearcall',
    'price_now_minor': 3800,
    'currency': 'GBP',
    'next_bill_at': '2026-12-19T09:00:00Z',
  },
  {
    'seat_id': 's-pay',
    'seat_status': 'pledged',
    'product_name': 'Payflow',
    'vendor_name': 'Payflow',
    'price_now_minor': 3800,
    'currency': 'GBP',
    'next_bill_at': null,
  },
];

FakePoolrApi cardsApi() => FakePoolrApi()
  ..table('payment_methods', cardRows())
  ..table('pool_seats', seatRows())
  ..onRpc('my_pools', (_) => myPools());

Map<String, Object?> lastCall(FakePoolrApi api, String name) => api.calls.lastWhere((c) => c.$2 == name).$3;

void main() {
  group('PaymentMethodsRepository', () {
    SupabasePaymentMethodsRepository repo(FakePoolrApi api, {Duration? poll}) =>
        SupabasePaymentMethodsRepository(api, businessId: () async => biz, pollEvery: poll);

    test('reads named columns of the business only, hides removed cards, default first', () async {
      final api = cardsApi();
      final cards = await repo(api).fetch();

      final select = api.calls.firstWhere((c) => c.$2 == 'payment_methods');
      expect(select.$1, 'select');
      expect(select.$3['columns'], ['id', 'brand', 'last4', 'exp_month', 'exp_year', 'is_default', 'removed_at']);
      expect(select.$3['business_id'], biz);
      expect(lastCall(api, 'pool_seats'), {
        'columns': ['id', 'payment_method_id', 'status'],
        'business_id': biz,
      });
      expect(lastCall(api, 'my_pools'), {'p_business_id': biz});

      expect(cards.map((c) => c.id), ['pm-visa', 'pm-mc']);
      final visa = cards.first;
      expect((visa.brand, visa.last4, visa.expMonth, visa.expYear, visa.isDefault), ('visa', '4242', 8, 2028, true));
      expect(cards[1].usedFor, isEmpty, reason: 'a left seat no longer uses the card');
    });

    test('maps the seats each card pays for', () async {
      final cards = await repo(cardsApi()).fetch();
      final uses = {for (final u in cards.first.usedFor) u.seatId: u};
      expect(uses.keys, unorderedEquals(['s-shield', 's-pay', 's-clear']));
      expect(uses['s-shield']!.productName, 'Shieldbox');
      expect(uses['s-shield']!.status, SeatStatus.active);
      expect(uses['s-shield']!.price, const Money(2400, 'GBP'));
      expect(uses['s-clear']!.status, SeatStatus.leaving);
      expect(uses['s-pay']!.status, SeatStatus.pledged);
      expect(uses['s-pay']!.price, isNull, reason: 'pledged seats are charged when the pool starts');
    });

    test('watch emits again when the webhook saves a new card (realtime nudge)', () async {
      final api = cardsApi();
      final seen = <List<String>>[];
      final sub = repo(api).watchPaymentMethods().listen((c) => seen.add([for (final x in c) x.id]));
      await pumpEventQueue();
      expect(seen, [
        ['pm-visa', 'pm-mc'],
      ]);
      expect(api.calls.where((c) => c.$1 == 'stream').single.$3, {'business_id': biz});

      api.table('payment_methods', [
        ...cardRows(),
        {
          'id': 'pm-new',
          'business_id': biz,
          'brand': 'visa',
          'last4': '0077',
          'exp_month': 3,
          'exp_year': 2031,
          'is_default': false,
          'removed_at': null,
        },
      ]);
      await pumpEventQueue();
      expect(seen.last, ['pm-visa', 'pm-mc', 'pm-new']);
      await sub.cancel();
    });

    test('watch polls, since payment_methods is not on realtime', () async {
      final api = cardsApi();
      final seen = <int>[];
      final sub = repo(
        api,
        poll: const Duration(milliseconds: 5),
      ).watchPaymentMethods().listen((c) => seen.add(c.length));
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(seen.length, greaterThan(2));
      await sub.cancel();
      final reads = api.calls.where((c) => c.$2 == 'payment_methods').length;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(api.calls.where((c) => c.$2 == 'payment_methods').length, reads, reason: 'stops when nobody watches');
    });

    test('remove calls remove_payment_method and re-reads', () async {
      final api = cardsApi()..onRpc('remove_payment_method', (_) => {'ok': true});
      final r = repo(api);
      final seen = <List<PaymentMethod>>[];
      final sub = r.watchPaymentMethods().listen(seen.add);
      await pumpEventQueue();
      await r.remove('pm-mc');
      await pumpEventQueue();
      expect(lastCall(api, 'remove_payment_method'), {'p_payment_method_id': 'pm-mc'});
      expect(seen.length, 2);
      await sub.cancel();
    });

    test('remove maps CARD_IN_USE and REAUTH_REQUIRED by code', () async {
      final api = cardsApi()..failRpc('remove_payment_method', 'CARD_IN_USE', hint: 'Move your pools first.');
      await expectLater(
        repo(api).remove('pm-visa'),
        throwsA(isA<PaymentMethodException>().having((e) => e.code, 'code', PaymentMethodException.cardInUse)),
      );
      api.failRpc('remove_payment_method', 'REAUTH_REQUIRED');
      await expectLater(repo(api).remove('pm-visa'), throwsA(isA<ReauthRequiredException>()));
      api.onRpc('remove_payment_method', (_) => throw const ReauthRequiredException());
      await expectLater(repo(api).remove('pm-visa'), throwsA(isA<ReauthRequiredException>()));
      api.failRpc('remove_payment_method', 'NOT_FOUND');
      await expectLater(
        repo(api).remove('pm-visa'),
        throwsA(isA<PoolrRpcException>().having((e) => e.code, 'code', 'NOT_FOUND')),
      );
    });

    test('setDefault calls set_default_payment_method; REAUTH_REQUIRED by type', () async {
      final api = cardsApi()..onRpc('set_default_payment_method', (_) => {'ok': true});
      await repo(api).setDefault('pm-mc');
      expect(lastCall(api, 'set_default_payment_method'), {'p_payment_method_id': 'pm-mc'});
      api.failRpc('set_default_payment_method', 'REAUTH_REQUIRED');
      await expectLater(repo(api).setDefault('pm-mc'), throwsA(isA<ReauthRequiredException>()));
    });

    test('changeSeatCard calls change_seat_card', () async {
      final api = cardsApi()..onRpc('change_seat_card', (_) => {'ok': true});
      await repo(api).changeSeatCard(seatId: 's-shield', paymentMethodId: 'pm-mc');
      expect(lastCall(api, 'change_seat_card'), {'p_seat_id': 's-shield', 'p_payment_method_id': 'pm-mc'});
    });

    test('no business: no cards, no calls', () async {
      final api = cardsApi();
      final cards = await SupabasePaymentMethodsRepository(api, businessId: () async => null).fetch();
      expect(cards, isEmpty);
      expect(api.calls, isEmpty);
    });
  });

  group('CardSetupRepository', () {
    Map<String, Object?> setupJson(Map<String, Object?> _) => {
      'client_secret': 'seti_fake_secret_fake',
      'customer_id': 'cus_fake',
      'ephemeral_key': 'ek_fake',
    };

    test('invokes stripe-setup-intent with the business and maps the result', () async {
      final api = cardsApi()..onInvoke('stripe-setup-intent', setupJson);
      final setup = await SupabaseCardSetupRepository(api).start(businessId: biz, makeDefault: false);
      expect(lastCall(api, 'stripe-setup-intent'), {'business_id': biz});
      expect(api.calls.singleWhere((c) => c.$2 == 'stripe-setup-intent').$1, 'invoke');
      expect(
        (setup.clientSecret, setup.customerId, setup.ephemeralKey),
        ('seti_fake_secret_fake', 'cus_fake', 'ek_fake'),
      );
      expect(setup.toString(), isNot(contains('secret')), reason: 'the client secret never goes to logs');
      expect(api.calls.where((c) => c.$2 == 'set_default_payment_method'), isEmpty);
    });

    test('REAUTH_REQUIRED from the function becomes ReauthRequiredException', () async {
      final api = cardsApi()
        ..onInvoke('stripe-setup-intent', (_) => throw const PoolrRpcException('REAUTH_REQUIRED', status: 401));
      await expectLater(
        SupabaseCardSetupRepository(api).start(businessId: biz, makeDefault: true),
        throwsA(isA<ReauthRequiredException>()),
      );
    });

    test('a reply without a client secret fails', () async {
      final api = cardsApi()..onInvoke('stripe-setup-intent', (_) => <String, Object?>{});
      await expectLater(
        SupabaseCardSetupRepository(api).start(businessId: biz, makeDefault: false),
        throwsA(isA<PoolrRpcException>()),
      );
    });

    test('make default: once the webhook saves the card, calls set_default_payment_method', () async {
      final api = cardsApi()
        ..onInvoke('stripe-setup-intent', setupJson)
        ..onRpc('set_default_payment_method', (_) => {'ok': true});
      final repo = SupabaseCardSetupRepository(api, pollEvery: const Duration(milliseconds: 2));
      await repo.start(businessId: biz, makeDefault: true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(api.calls.where((c) => c.$2 == 'set_default_payment_method'), isEmpty, reason: 'no new card yet');

      api.table('payment_methods', [
        ...cardRows(),
        {
          'id': 'pm-new',
          'business_id': biz,
          'brand': 'visa',
          'last4': '0077',
          'exp_month': 3,
          'exp_year': 2031,
          'is_default': false,
          'removed_at': null,
        },
      ]);
      await repo.pendingDefault!.timeout(const Duration(seconds: 2));
      expect(lastCall(api, 'set_default_payment_method'), {'p_payment_method_id': 'pm-new'});
      expect(api.calls.where((c) => c.$2 == 'set_default_payment_method').length, 1);
    });

    test('make default: a first card the webhook already made default needs no call', () async {
      final api = FakePoolrApi()
        ..table('payment_methods', [])
        ..onInvoke('stripe-setup-intent', setupJson);
      final repo = SupabaseCardSetupRepository(api, pollEvery: const Duration(milliseconds: 2));
      await repo.start(businessId: biz, makeDefault: true);
      api.table('payment_methods', [
        {
          'id': 'pm-first',
          'business_id': biz,
          'brand': 'visa',
          'last4': '0077',
          'exp_month': 3,
          'exp_year': 2031,
          'is_default': true,
          'removed_at': null,
        },
      ]);
      await repo.pendingDefault!.timeout(const Duration(seconds: 2));
      expect(api.calls.where((c) => c.$2 == 'set_default_payment_method'), isEmpty);
    });

    test('make default: gives up when no card appears (sheet cancelled)', () async {
      final api = cardsApi()..onInvoke('stripe-setup-intent', setupJson);
      final repo = SupabaseCardSetupRepository(
        api,
        pollEvery: const Duration(milliseconds: 2),
        waitForCard: const Duration(milliseconds: 15),
      );
      await repo.start(businessId: biz, makeDefault: true);
      await repo.pendingDefault!.timeout(const Duration(seconds: 2));
      expect(api.calls.where((c) => c.$2 == 'set_default_payment_method'), isEmpty);
    });
  });

  group('BillingRepository', () {
    const hosts = {'poolr.co.uk', 'abc.supabase.co'};

    List<Map<String, Object?>> charges() => [
      {
        'id': 'ch-1',
        'seat_id': 's-shield',
        'business_id': biz,
        'pool_id': 'p-1',
        'kind': 'pool_period',
        'amount_minor': 2400,
        'currency': 'GBP',
        'status': 'succeeded',
        'invoice_number': 'SB-1182',
        'paid_at': '2026-11-12T09:01:00Z',
        'created_at': '2026-11-12T09:00:00Z',
      },
      {
        'id': 'ch-2',
        'seat_id': 's-left',
        'business_id': biz,
        'pool_id': 'p-9',
        'kind': 'leaver_month',
        'amount_minor': 1900,
        'currency': 'GBP',
        'status': 'succeeded',
        'invoice_number': 'BD-0310',
        'paid_at': '2026-11-01T09:01:00Z',
        'created_at': '2026-11-01T09:00:00Z',
      },
      {
        'id': 'ch-3',
        'seat_id': 's-shield',
        'business_id': biz,
        'pool_id': 'p-1',
        'kind': 'pool_period',
        'amount_minor': 2400,
        'currency': 'GBP',
        'status': 'failed',
        'invoice_number': null,
        'paid_at': null,
        'created_at': '2026-12-01T09:00:00Z',
      },
      {
        'id': 'ch-4',
        'seat_id': 's-shield',
        'business_id': biz,
        'pool_id': 'p-1',
        'kind': 'one_off',
        'amount_minor': 5000,
        'currency': 'GBP',
        'status': 'succeeded',
        'invoice_number': 'SB-0900',
        'paid_at': '2025-12-30T09:01:00Z',
        'created_at': '2025-12-30T09:00:00Z',
      },
    ];

    FakePoolrApi billingApi() => cardsApi()
      ..table('charges', charges())
      ..table('businesses', [
        {'id': biz, 'invoice_email': 'accounts@example.com'},
      ])
      ..onRpc(
        'my_pools_summary',
        (_) => {
          'currency': 'GBP',
          'monthly_total_minor': 6200,
          'saved_this_year_minor': 41800,
          'next_payment': {
            'amount_minor': 2400,
            'due_at': '2026-12-12T09:00:00Z',
            'product_name': 'Shieldbox',
            'vendor_name': 'Shieldbox Ltd',
          },
        },
      );

    SupabaseBillingRepository repo(FakePoolrApi api) =>
        SupabaseBillingRepository(api, trustedHosts: hosts, clock: () => DateTime.utc(2026, 12, 6));

    test('reads charges with named columns only (never fee or vendor share)', () async {
      final api = billingApi();
      await repo(api).overview(biz);
      final cols = lastCall(api, 'charges')['columns']! as List<String>;
      expect(cols, [
        'id',
        'seat_id',
        'pool_id',
        'kind',
        'amount_minor',
        'currency',
        'status',
        'invoice_number',
        'paid_at',
        'created_at',
      ]);
      expect(cols, isNot(contains('fee_minor')));
      expect(cols, isNot(contains('vendor_minor')));
      expect(lastCall(api, 'charges')['business_id'], biz);
      expect(lastCall(api, 'my_pools_summary'), {'p_business_id': biz});
      expect(lastCall(api, 'my_pools'), {'p_business_id': biz});
      expect(lastCall(api, 'businesses'), {
        'columns': ['id', 'invoice_email'],
        'id': biz,
      });
    });

    test('maps summary, paid, upcoming and details', () async {
      final o = await repo(billingApi()).overview(biz);

      expect(o.summary.year, 2026);
      expect(o.summary.saved, const Money(41800, 'GBP'));
      expect(o.summary.spent, const Money(4300, 'GBP'), reason: 'succeeded and paid in 2026 only');

      expect(o.paid.map((c) => c.chargeId), ['ch-1', 'ch-2', 'ch-4']);
      final p = o.paid.first;
      expect(p.vendorName, 'Shieldbox Ltd');
      expect(p.amount, const Money(2400, 'GBP'));
      expect(p.paidAt, DateTime.utc(2026, 11, 12, 9, 1));
      expect(p.invoiceNumber, 'SB-1182');
      expect(p.kind, ChargeKind.poolPeriod);
      expect(p.priceDroppedTo, isNull);
      expect(o.paid[1].kind, ChargeKind.leaverMonth);
      expect(o.paid[1].vendorName, 'BD-0310', reason: 'left pool: no vendor name in the contract');
      expect(o.paid[2].kind, ChargeKind.oneOff);

      expect(o.upcoming.map((u) => u.seatId), ['s-shield', 's-clear', 's-pay']);
      final u = o.upcoming.first;
      expect(u.vendorName, 'Shieldbox Ltd');
      expect(u.amount, const Money(2400, 'GBP'));
      expect(u.dueAt, DateTime.utc(2026, 12, 12, 9));
      expect((u.card!.brand, u.card!.last4), ('visa', '4242'));
      expect(o.upcoming.last.dueAt, isNull, reason: 'pledged: charged when the pool starts');

      expect(o.details.invoiceEmail, 'accounts@example.com');
      expect(o.details.vatNumber, isNull);
    });

    test('invoice-pdf: opens only https links on the app or Supabase host', () async {
      final api = billingApi();
      String? reply;
      api.onInvoke('invoice-pdf', (_) => {'signed_url': reply});

      reply = 'https://abc.supabase.co/storage/v1/object/sign/invoices/x.pdf?token=t';
      expect(await repo(api).invoiceUrl('ch-1'), reply);
      expect(lastCall(api, 'invoice-pdf'), {'charge_id': 'ch-1'});
      expect(api.calls.lastWhere((c) => c.$2 == 'invoice-pdf').$1, 'invoke');

      for (final bad in [
        'http://abc.supabase.co/x.pdf',
        'https://evil.example/x.pdf',
        'https://abc.supabase.co.evil.example/x.pdf',
        'javascript:alert(1)',
        '',
        null,
      ]) {
        reply = bad;
        expect(await repo(api).invoiceUrl('ch-1'), isNull, reason: '$bad');
      }
    });

    test('set_invoice_email sends the params; REAUTH_REQUIRED by type', () async {
      final api = billingApi()..onRpc('set_invoice_email', (_) => {'ok': true});
      await repo(api).setInvoiceEmail(biz, ' new@example.com ');
      expect(lastCall(api, 'set_invoice_email'), {'p_business_id': biz, 'p_email': 'new@example.com'});
      api.failRpc('set_invoice_email', 'REAUTH_REQUIRED');
      await expectLater(repo(api).setInvoiceEmail(biz, 'a@example.com'), throwsA(isA<ReauthRequiredException>()));
      api.failRpc('set_invoice_email', 'INVALID_INPUT');
      await expectLater(
        repo(api).setInvoiceEmail(biz, 'nope'),
        throwsA(isA<PoolrRpcException>().having((e) => e.code, 'code', 'INVALID_INPUT')),
      );
    });

    test('contract gaps: year download is unavailable, VAT number fails without a call', () async {
      final api = billingApi();
      expect(await repo(api).yearInvoicesUrl(biz, 2026), isNull);
      await expectLater(repo(api).setVatNumber(biz, 'GB1'), throwsA(isA<PoolrRpcException>()));
      expect(api.calls, isEmpty);
    });
  });

  group('WalletRepository', () {
    test('default card: brand and last 4 of the default, removed and other businesses ignored', () async {
      final api = cardsApi();
      final card = await SupabaseWalletRepository(api, businessId: () async => biz).defaultCard();
      expect((card!.id, card.brand, card.last4, card.isDefault), ('pm-visa', 'visa', '4242', true));
      expect(lastCall(api, 'payment_methods')['business_id'], biz);
    });

    test('default card: null without a default or a business', () async {
      final api = FakePoolrApi()..table('payment_methods', [cardRows().first]);
      expect(await SupabaseWalletRepository(api, businessId: () async => biz).defaultCard(), isNull);
      expect(await SupabaseWalletRepository(api, businessId: () async => null).defaultCard(), isNull);
    });

    test('invoice email from businesses, else the fallback', () async {
      final api = FakePoolrApi()
        ..table('businesses', [
          {'id': biz, 'invoice_email': 'accounts@example.com'},
          {'id': 'b-empty', 'invoice_email': null},
        ]);
      expect(await SupabaseWalletRepository(api, businessId: () async => biz).invoiceEmail(), 'accounts@example.com');
      expect(lastCall(api, 'businesses'), {
        'columns': ['id', 'invoice_email'],
        'id': biz,
      });
      final empty = SupabaseWalletRepository(
        api,
        businessId: () async => 'b-empty',
        fallbackEmail: () => 'me@example.com',
      );
      expect(await empty.invoiceEmail(), 'me@example.com');
    });
  });

  group('mapper', () {
    test('seat statuses and charge kinds', () {
      expect(seatStatusFromWire('notice'), SeatStatus.leaving);
      expect(seatStatusFromWire('cancelled'), SeatStatus.ended);
      expect(seatStatusFromWire('weird'), isNull);
      expect(chargeKindFromWire('leaver_month'), ChargeKind.leaverMonth);
      expect(chargeKindFromWire('one_off'), ChargeKind.oneOff);
      expect(chargeKindFromWire('pool_period'), ChargeKind.poolPeriod);
    });

    test('times are UTC; money from minor + currency', () {
      expect(parseTime('2026-12-12T09:00:00+01:00'), DateTime.utc(2026, 12, 12, 8));
      expect(parseTime(null), isNull);
      expect(moneyOf(2400, 'gbp'), const Money(2400, 'GBP'));
    });

    test('mapCardError leaves other errors alone', () {
      final other = StateError('x');
      expect(mapCardError(other), same(other));
    });
  });
}
