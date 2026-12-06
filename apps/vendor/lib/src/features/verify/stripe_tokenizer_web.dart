import 'dart:js_interop';

import 'bank_tokenizer.dart';

/// Stripe.js v3 (`<script src="https://js.stripe.com/v3">` in web/index.html).
BankTokenizer createStripeTokenizer(String publishableKey) => _StripeJsTokenizer(publishableKey);

/// `window.Stripe`, null until the script has loaded.
@JS('Stripe')
external JSFunction? get _stripeLoaded;

/// `Stripe(publishableKey)`.
@JS('Stripe')
external _Stripe _stripe(String publishableKey);

extension type _Stripe._(JSObject _) implements JSObject {
  external JSPromise<_TokenResult> createToken(String type, _BankAccountData data);
}

/// The fields Stripe.js wants for a `bank_account` token.
extension type _BankAccountData._(JSObject _) implements JSObject {
  external factory _BankAccountData({
    String country,
    String currency,
    // ignore: non_constant_identifier_names
    String routing_number,
    // ignore: non_constant_identifier_names
    String account_number,
    // ignore: non_constant_identifier_names
    String account_holder_name,
    // ignore: non_constant_identifier_names
    String account_holder_type,
  });
}

extension type _TokenResult._(JSObject _) implements JSObject {
  external _Token? get token;
  external _StripeError? get error;
}

extension type _Token._(JSObject _) implements JSObject {
  external String get id;
}

extension type _StripeError._(JSObject _) implements JSObject {
  external String? get message;
}

class _StripeJsTokenizer implements BankTokenizer {
  _StripeJsTokenizer(this._publishableKey);

  final String _publishableKey;
  _Stripe? _instance;

  @override
  Future<String> tokenize({
    required String accountHolderName,
    required String sortCode,
    required String accountNumber,
  }) async {
    if (_stripeLoaded == null) throw const BankTokenException();
    final stripe = _instance ??= _stripe(_publishableKey);
    final _TokenResult result;
    try {
      result = await stripe
          .createToken(
            'bank_account',
            _BankAccountData(
              country: 'GB',
              currency: 'gbp',
              routing_number: sortCode.replaceAll(RegExp(r'\D'), ''),
              account_number: accountNumber,
              account_holder_name: accountHolderName,
              account_holder_type: 'company',
            ),
          )
          .toDart;
    } on Object {
      // Network failure inside Stripe.js. Nothing about the details is kept.
      throw const BankTokenException();
    }
    final token = result.token;
    if (token != null) return token.id;
    throw BankTokenException(result.error?.message);
  }
}
