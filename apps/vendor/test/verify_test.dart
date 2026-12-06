import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart' show ReauthRequiredException;
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_vendor/src/common/confirm_code_dialog.dart';
import 'package:poolr_vendor/src/data/backend.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/verify/bank_tokenizer.dart';
import 'package:poolr_vendor/src/features/verify/verify_repository.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

Finder _field(int i) => find.byType(TextField).at(i);

/// Types the board's sample details (name, sort code, account number).
Future<void> _fillBoardSample(WidgetTester tester) async {
  await tester.enterText(_field(0), 'Clearcall Ltd');
  await tester.enterText(_field(1), '204577');
  await tester.enterText(_field(2), '41829930');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

/// The `vendor-bank-account` bodies sent, oldest first.
List<Map<String, Object?>> _bankCalls(VendorTestApp app) => [
  for (final c in app.api.calls)
    if (c.$1 == 'invoke' && c.$2 == 'vendor-bank-account') c.$3,
];

const _sentBody = {'vendor_id': sampleVendorId, 'bank_token': 'btok_sample', 'account_number': '41829930'};

/// A tokenizer that fails like Stripe.js does, or waits for [gate].
class _TestTokenizer implements BankTokenizer {
  _TestTokenizer({this.error, this.gate});

  final BankTokenException? error;
  final Completer<void>? gate;
  int calls = 0;

  @override
  Future<String> tokenize({
    required String accountHolderName,
    required String sortCode,
    required String accountNumber,
  }) async {
    calls++;
    await gate?.future;
    if (error != null) throw error!;
    return FakeBankTokenizer.token;
  }
}

Future<void> _continue(WidgetTester tester) async {
  await tester.tap(find.text('Continue to your product'));
  await tester.pumpAndSettle();
}

const _copNote = 'We confirm this account with your bank (Confirmation of Payee) before your first payout.';

void main() {
  testWidgets('shows step 2 of 2 with the board copy', (tester) async {
    await pumpVendorApp(tester, location: Routes.signUpBank);
    expect(find.text('Sell on Poolr · step 2 of 2'), findsOneWidget);
    expect(find.text('Add the business bank account'), findsOneWidget);
    expect(find.text('Your name, Clearcall Ltd · 13998201'), findsOneWidget);
    expect(find.text('Clearcall Ltd · United Kingdom · GBP'), findsOneWidget);
    expect(find.text("If the names don't match"), findsOneWidget);
    expect(find.text("That's all for now"), findsOneWidget);
    expect(find.text('Name on the account'), findsOneWidget);
    expect(find.text('Sort code'), findsOneWidget);
    expect(find.text('Account number'), findsOneWidget);
  });

  testWidgets('empty: no bank confirmation and Continue does nothing', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.signUpBank);
    expect(find.textContaining('Your bank confirms'), findsNothing);
    await tester.tap(find.text('Continue to your product'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.signUpBank);
    await expectScreen(tester, 'verify_empty');
  });

  testWidgets('sort code shows as 00-00-00, digits only, with length limits', (tester) async {
    await pumpVendorApp(tester, location: Routes.signUpBank);
    await tester.enterText(_field(1), '20a45779999');
    await tester.enterText(_field(2), '4182993012');
    await tester.pump();
    expect(find.text('20-45-77'), findsOneWidget);
    expect(find.text('41829930'), findsOneWidget);
    final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields[1].keyboardType, TextInputType.number);
    expect(fields[2].keyboardType, TextInputType.number);
  });

  testWidgets('a short account number does not confirm', (tester) async {
    await pumpVendorApp(tester, location: Routes.signUpBank);
    await tester.enterText(_field(0), 'Clearcall Ltd');
    await tester.enterText(_field(1), '204577');
    await tester.enterText(_field(2), '4182993');
    await tester.pump();
    expect(find.textContaining('Your bank confirms'), findsNothing);
  });

  testWidgets('filled as on the board: no instant confirmation, golden, Continue goes to vetting', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.signUpBank);
    await _fillBoardSample(tester);
    // Poolr checks the account during vetting, so nothing claims it's confirmed yet.
    expect(find.textContaining('Your bank confirms'), findsNothing);
    expect(find.text(_copNote), findsOneWidget);
    expect(find.textContaining('in seconds'), findsNothing);
    await expectScreen(tester, 'verify');

    await tester.tap(find.text('Continue to your product'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.vetting);
  });

  testWidgets('the vetting link and the sidebar open their pages', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.signUpBank);
    await tester.tap(find.text('vetting'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.vetting);

    await app.go(Routes.signUpBank);
    await tester.tap(find.text('Payouts'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.payouts);
  });

  testWidgets('phone: fits without overflow, filled', (tester) async {
    await pumpVendorApp(tester, location: Routes.signUpBank, size: phone);
    await _fillBoardSample(tester);
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  group('wired to vendor-bank-account', () {
    test('StripeConfig refuses secret and restricted keys', () {
      expect(() => const StripeConfig('sk_live_x').check(), throwsStateError);
      expect(() => const StripeConfig('rk_test_x').check(), throwsStateError);
      expect(() => const StripeConfig('nonsense').check(), throwsStateError);
      expect(() => const StripeConfig('pk_test_x').check(), returnsNormally);
      expect(const StripeConfig('').isConfigured, isFalse);
    });

    test('SavedBankAccount maps the answer, nulls stay null', () {
      final a = SavedBankAccount.fromJson({
        'bank_name': 'Barclays',
        'last4': '9930',
        'name_matches': true,
        'payouts_paused_until': '2026-12-08T19:00:00Z',
        'bank_check': {'status': 'needed'},
      });
      expect(a.bankName, 'Barclays');
      expect(a.last4, '9930');
      expect(a.nameMatches, isTrue);
      expect(a.payoutsPausedUntil, DateTime.utc(2026, 12, 8, 19));
      final empty = SavedBankAccount.fromJson(const {});
      expect(empty.bankName, isNull);
      expect(empty.payoutsPausedUntil, isNull);
    });

    testWidgets('Continue sends the token and account number, then clears the form', (tester) async {
      final app = await pumpVendorApp(tester, location: Routes.signUpBank);
      await _fillBoardSample(tester);
      await _continue(tester);
      expect(_bankCalls(app), [_sentBody]);
      // The sort code and name never leave the browser except inside the token.
      expect(_bankCalls(app).single.keys, unorderedEquals(['vendor_id', 'bank_token', 'account_number']));
      expect(app.router.state.uri.path, Routes.vetting);

      // Back on the step, nothing typed earlier is still there.
      await app.go(Routes.signUpBank);
      expect(find.text('41829930'), findsNothing);
      expect(find.text('20-45-77'), findsNothing);
    });

    testWidgets('REAUTH_REQUIRED asks for the emailed code, then saves', (tester) async {
      final app = await pumpVendorApp(
        tester,
        location: Routes.signUpBank,
        setUp: (api, _) {
          var asked = false;
          api.onInvoke('vendor-bank-account', (_) {
            if (!asked) {
              asked = true;
              throw const ReauthRequiredException();
            }
            return {'bank_name': 'Barclays', 'last4': '9930', 'name_matches': true};
          });
        },
      );
      await _fillBoardSample(tester);
      await _continue(tester);
      expect(find.byType(ConfirmCodeDialog), findsOneWidget);
      expect(app.auth.codesSentTo, ['tom@payflow.example.com']);
      await tester.enterText(
        find.descendant(of: find.byType(ConfirmCodeDialog), matching: find.byType(TextField)),
        '123456',
      );
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmCodeDialog), findsNothing);
      expect(_bankCalls(app), [_sentBody, _sentBody]);
      expect(app.router.state.uri.path, Routes.vetting);
    });

    testWidgets('closing "Confirm it\'s you" stays on the step with no error', (tester) async {
      final app = await pumpVendorApp(
        tester,
        location: Routes.signUpBank,
        setUp: (api, _) => api.onInvoke('vendor-bank-account', (_) => throw const ReauthRequiredException()),
      );
      await _fillBoardSample(tester);
      await _continue(tester);
      await tester.tap(find.descendant(of: find.byType(ConfirmCodeDialog), matching: find.bySemanticsLabel('Close')));
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmCodeDialog), findsNothing);
      expect(app.router.state.uri.path, Routes.signUpBank);
      expect(find.text('41829930'), findsOneWidget);
      expect(_bankCalls(app), hasLength(1));
    });

    testWidgets('Continue is disabled while working', (tester) async {
      final gate = Completer<void>();
      final tokenizer = _TestTokenizer(gate: gate);
      final app = await pumpVendorApp(
        tester,
        location: Routes.signUpBank,
        overrides: [bankTokenizerProvider.overrideWithValue(tokenizer)],
      );
      await _fillBoardSample(tester);
      await tester.tap(find.text('Continue to your product'));
      await tester.pump();
      final button = find.ancestor(of: find.text('Continue to your product'), matching: find.byType(InkWell));
      expect(tester.widget<InkWell>(button).onTap, isNull);
      await tester.tap(find.text('Continue to your product'));
      await tester.pump();
      expect(tokenizer.calls, 1);

      gate.complete();
      await tester.pumpAndSettle();
      expect(_bankCalls(app), [_sentBody]);
      expect(app.router.state.uri.path, Routes.vetting);
    });

    Future<VendorTestApp> refused(WidgetTester tester, String code, {String? hint}) => pumpVendorApp(
      tester,
      location: Routes.signUpBank,
      setUp: (api, _) =>
          api.onInvoke('vendor-bank-account', (_) => throw PoolrRpcException(code, hint: hint, status: 400)),
    );

    testWidgets('INVALID_INPUT shows the hint and keeps the form', (tester) async {
      final app = await refused(tester, 'INVALID_INPUT', hint: "The account number doesn't match the bank details");
      await _fillBoardSample(tester);
      await _continue(tester);
      expect(find.text("The account number doesn't match the bank details"), findsOneWidget);
      expect(app.router.state.uri.path, Routes.signUpBank);
      expect(find.text('41829930'), findsOneWidget);
      await expectScreen(tester, 'verify_wire_invalid_input');
    });

    testWidgets('RATE_LIMITED says try again tomorrow', (tester) async {
      await refused(tester, 'RATE_LIMITED');
      await _fillBoardSample(tester);
      await _continue(tester);
      expect(find.text("You've changed your bank details too many times today. Try again tomorrow."), findsOneWidget);
      await expectScreen(tester, 'verify_wire_rate_limited');
    });

    testWidgets('NOT_ALLOWED says only the owner can do this', (tester) async {
      await refused(tester, 'NOT_ALLOWED');
      await _fillBoardSample(tester);
      await _continue(tester);
      expect(find.text('Only the owner can add the bank account.'), findsOneWidget);
      await expectScreen(tester, 'verify_wire_not_allowed');
    });

    testWidgets('any other failure shows a plain sentence and Continue works again', (tester) async {
      final app = await refused(tester, 'UNKNOWN', hint: 'raw text that must not show');
      await _fillBoardSample(tester);
      await _continue(tester);
      expect(find.text("We couldn't save the bank account. Please try again."), findsOneWidget);
      expect(find.text('raw text that must not show'), findsNothing);
      await expectScreen(tester, 'verify_wire_error');

      app.api.onInvoke('vendor-bank-account', (_) => {'bank_name': 'Barclays', 'last4': '9930'});
      await _continue(tester);
      expect(app.router.state.uri.path, Routes.vetting);
    });

    testWidgets('a Stripe refusal shows Stripe\'s message and calls nothing', (tester) async {
      final app = await pumpVendorApp(
        tester,
        location: Routes.signUpBank,
        overrides: [
          bankTokenizerProvider.overrideWithValue(
            _TestTokenizer(error: const BankTokenException('Your routing number is invalid.')),
          ),
        ],
      );
      await _fillBoardSample(tester);
      await _continue(tester);
      expect(find.text('Your routing number is invalid.'), findsOneWidget);
      expect(_bankCalls(app), isEmpty);
      await expectScreen(tester, 'verify_wire_tokenize_error');
    });

    testWidgets('a Stripe failure with no message asks to check the details', (tester) async {
      await pumpVendorApp(
        tester,
        location: Routes.signUpBank,
        overrides: [bankTokenizerProvider.overrideWithValue(_TestTokenizer(error: const BankTokenException()))],
      );
      await _fillBoardSample(tester);
      await _continue(tester);
      expect(find.text('Check the sort code and account number.'), findsOneWidget);
    });

    testWidgets('with no current vendor, Continue shows an error and stays', (tester) async {
      final app = await pumpVendorApp(
        tester,
        location: Routes.signUpBank,
        overrides: [currentVendorProvider.overrideWithValue(null)],
      );
      await _fillBoardSample(tester);
      await _continue(tester);
      expect(_bankCalls(app), isEmpty);
      expect(find.text("We couldn't save the bank account. Please try again."), findsOneWidget);
      expect(app.router.state.uri.path, Routes.signUpBank);
      expect(find.text('41829930'), findsOneWidget);
    });

    testWidgets('BANK_IN_STRIPE points to the Stripe payouts page', (tester) async {
      final app = await refused(tester, 'BANK_IN_STRIPE', hint: 'raw text that must not show');
      await _fillBoardSample(tester);
      await _continue(tester);
      expect(
        find.text('Change your bank account in your Stripe payouts page, then come back to confirm it.'),
        findsOneWidget,
      );
      expect(find.text('raw text that must not show'), findsNothing);
      expect(app.router.state.uri.path, Routes.signUpBank);
      await expectScreen(tester, 'verify_wire_bank_in_stripe');
    });
  });

  group('bank tokenizer choice', () {
    ProviderContainer container({required bool supabase, String stripeKey = ''}) {
      final c = ProviderContainer(
        overrides: [
          supabaseConfiguredProvider.overrideWithValue(supabase),
          stripeConfigProvider.overrideWithValue(StripeConfig(stripeKey)),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('sample mode (no Supabase config) uses the fake', () {
      expect(container(supabase: false).read(bankTokenizerProvider), isA<FakeBankTokenizer>());
    });

    test('a real backend with no Stripe key refuses with a plain message', () async {
      final tokenizer = container(supabase: true).read(bankTokenizerProvider);
      expect(tokenizer, isNot(isA<FakeBankTokenizer>()));
      await expectLater(
        tokenizer.tokenize(accountHolderName: 'Clearcall Ltd', sortCode: '20-45-77', accountNumber: '41829930'),
        throwsA(
          isA<BankTokenException>().having(
            (e) => e.message,
            'message',
            "Bank details can't be saved right now. Please contact Poolr.",
          ),
        ),
      );
    });

    test('a real backend with a secret Stripe key refuses to build', () {
      expect(() => container(supabase: true, stripeKey: 'sk_test_x').read(bankTokenizerProvider), throwsA(anything));
    });

    testWidgets('a real backend with no Stripe key: the message shows and nothing is sent', (tester) async {
      final app = await pumpVendorApp(
        tester,
        location: Routes.signUpBank,
        overrides: [
          supabaseConfiguredProvider.overrideWithValue(true),
          stripeConfigProvider.overrideWithValue(const StripeConfig('')),
        ],
      );
      await _fillBoardSample(tester);
      await _continue(tester);
      expect(find.text("Bank details can't be saved right now. Please contact Poolr."), findsOneWidget);
      expect(_bankCalls(app), isEmpty);
      expect(app.router.state.uri.path, Routes.signUpBank);
    });
  });
}
