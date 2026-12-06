import 'package:poolr_core/poolr_core.dart';
import 'package:test/test.dart';

void main() {
  group('Money', () {
    test('formats whole pounds without pence, like the boards', () {
      expect(const MoneyFormat().format(const Money.whole(38, 'GBP')), '£38');
      expect(const MoneyFormat().format(const Money(3850, 'GBP')), '£38.50');
    });

    test('formats US dollars for the US locale', () {
      expect(const MoneyFormat(locale: 'en_US').format(const Money.whole(29, 'USD')), r'$29');
    });

    test('percent off rounds to the nearest whole number', () {
      expect(const Money.whole(38, 'GBP').percentOff(const Money.whole(55, 'GBP')), 31);
      expect(const Money.whole(28, 'GBP').percentOff(const Money.whole(40, 'GBP')), 30);
    });

    test('refuses to mix currencies', () {
      expect(() => const Money.whole(1, 'GBP') + const Money.whole(1, 'USD'), throwsArgumentError);
    });
  });

  group('Deal pricing', () {
    final deal = SampleData.payflowDeal;

    test('price only goes down as the pool grows', () {
      expect(deal.priceAt(1), const Money.whole(38, 'GBP'));
      expect(deal.priceAt(3), const Money.whole(38, 'GBP'));
      expect(deal.priceAt(4), const Money.whole(34, 'GBP'));
      expect(deal.priceAt(5), const Money.whole(30, 'GBP'));
      for (var s = 1; s < deal.maxSeats; s++) {
        expect(deal.priceAt(s + 1).compareTo(deal.priceAt(s)), lessThanOrEqualTo(0));
      }
    });

    test('pool counts seats needed to start', () {
      expect(SampleData.payflowPool.toStart, 2);
      expect(SampleData.payflowPool.openSeats, 4);
    });

    test('member initials skip Ltd', () {
      expect(SampleData.brightDental.initials, 'BD');
      expect(PoolMember(businessName: 'Kettle & Co', joinedAt: _d).initials, 'KC');
    });
  });
}

final _d = DateTime(2026);
