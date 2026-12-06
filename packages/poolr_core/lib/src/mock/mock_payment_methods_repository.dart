import 'dart:async';

import '../models/money.dart';
import '../models/my_pools.dart';
import '../models/payment_method.dart';
import '../repositories/payment_methods_repository.dart';
import '../repositories/reauth_required.dart';

/// In-memory cards seeded with the "Payment methods" board. Refuses to
/// remove a card a seat depends on, as the server does. With
/// [requireReauth], the first removal fails with REAUTH_REQUIRED (C5).
class MockPaymentMethodsRepository implements PaymentMethodsRepository {
  MockPaymentMethodsRepository({List<PaymentMethod>? cards, this.requireReauth = false})
    : _cards = [...cards ?? PaymentMethodsSampleData.cards];

  final List<PaymentMethod> _cards;
  final _changes = StreamController<void>.broadcast();
  bool requireReauth;

  List<PaymentMethod> _sorted() => [..._cards.where((c) => c.isDefault), ..._cards.where((c) => !c.isDefault)];

  @override
  Stream<List<PaymentMethod>> watchPaymentMethods() async* {
    yield _sorted();
    yield* _changes.stream.map((_) => _sorted());
  }

  @override
  Future<void> remove(String paymentMethodId) async {
    if (requireReauth) {
      requireReauth = false;
      throw const ReauthRequiredException();
    }
    final card = _cards.firstWhere((c) => c.id == paymentMethodId);
    if (card.usedFor.isNotEmpty || card.isDefault) {
      throw const PaymentMethodException(PaymentMethodException.cardInUse);
    }
    _cards.remove(card);
    _changes.add(null);
  }

  @override
  Future<void> setDefault(String paymentMethodId) async {
    for (var i = 0; i < _cards.length; i++) {
      final c = _cards[i];
      _cards[i] = PaymentMethod(
        id: c.id,
        brand: c.brand,
        last4: c.last4,
        expMonth: c.expMonth,
        expYear: c.expYear,
        isDefault: c.id == paymentMethodId,
        usedFor: c.usedFor,
      );
    }
    _changes.add(null);
  }
}

/// The board's two cards: the default Visa paying for Shieldbox, Clearcall
/// and the Payflow pledge, and an unused Mastercard.
abstract final class PaymentMethodsSampleData {
  static const cards = [
    PaymentMethod(
      id: 'pm_4242',
      brand: 'visa',
      last4: '4242',
      expMonth: 8,
      expYear: 2028,
      isDefault: true,
      usedFor: [
        CardUse(
          seatId: 's_shieldbox',
          productName: 'Shieldbox',
          status: SeatStatus.active,
          price: Money.whole(24, 'GBP'),
        ),
        CardUse(
          seatId: 's_clearcall',
          productName: 'Clearcall',
          status: SeatStatus.active,
          price: Money.whole(38, 'GBP'),
        ),
        CardUse(seatId: 's_payflow', productName: 'Payflow', status: SeatStatus.pledged),
      ],
    ),
    PaymentMethod(id: 'pm_8810', brand: 'mastercard', last4: '8810', expMonth: 2, expYear: 2027),
  ];
}
