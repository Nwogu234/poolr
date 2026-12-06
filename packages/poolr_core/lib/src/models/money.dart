import 'package:intl/intl.dart';
import 'package:meta/meta.dart';

/// An amount of money in integer minor units (pence, cents) with its
/// ISO 4217 currency code. This is how the backend stores every amount.
@immutable
class Money implements Comparable<Money> {
  const Money(this.minor, this.currency);

  /// Builds from whole units, e.g. `Money.whole(38, 'GBP')` is £38.00.
  const Money.whole(int units, this.currency) : minor = units * 100;

  final int minor;
  final String currency;

  bool get isZero => minor == 0;

  Money operator +(Money other) {
    _check(other);
    return Money(minor + other.minor, currency);
  }

  Money operator -(Money other) {
    _check(other);
    return Money(minor - other.minor, currency);
  }

  Money operator *(int times) => Money(minor * times, currency);

  /// Whole-number percentage saved against [usual], rounded to nearest.
  int percentOff(Money usual) {
    _check(usual);
    if (usual.minor <= 0) return 0;
    return (((usual.minor - minor) * 100) / usual.minor).round();
  }

  void _check(Money other) {
    if (other.currency != currency) {
      throw ArgumentError('Currency mismatch: $currency vs ${other.currency}');
    }
  }

  @override
  int compareTo(Money other) {
    _check(other);
    return minor.compareTo(other.minor);
  }

  @override
  bool operator ==(Object other) => other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);

  @override
  String toString() => '$minor $currency';
}

/// Formats money the way the boards do: "£38" for whole amounts,
/// "£38.50" otherwise. The locale decides symbol placement and separators.
class MoneyFormat {
  const MoneyFormat({this.locale = 'en_GB'});

  final String locale;

  String format(Money m) {
    final whole = m.minor % 100 == 0;
    final f = NumberFormat.simpleCurrency(locale: locale, name: m.currency, decimalDigits: whole ? 0 : 2);
    return f.format(m.minor / 100);
  }
}
