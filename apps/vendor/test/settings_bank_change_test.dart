import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart' show ReauthRequiredException;
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_vendor/src/common/confirm_code_dialog.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/settings/settings_bank_change.dart';
import 'package:poolr_vendor/src/features/settings/settings_fixtures.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

/// Board V8 is taller than the other computer boards.
const _board = Size(1440, 1240);

const _number = '12345678';

/// Signs in as Payflow's [role]. Support gets no bank, as the backend does.
void Function(FakePoolrApi, FakeAuthRepository) _as(String role) => (api, _) {
  api.onRpc(
    'my_vendors',
    (_) => [
      {
        'vendor_id': sampleVendorId,
        'business_name': 'Payflow Ltd',
        'trading_name': 'Payflow',
        'country_code': 'GB',
        'currency': 'GBP',
        'status': 'approved',
        'role': role,
      },
    ],
  );
  if (role == 'support') {
    api.onRpc('vendor_settings', (_) => {...sampleVendorSettingsJson(), 'invites': <Object?>[], 'bank': null});
  }
};

List<Map<String, Object?>> _invokes(VendorTestApp app, String fn) => [
  for (final c in app.api.calls)
    if (c.$1 == 'invoke' && c.$2 == fn) c.$3,
];

/// The links the opener was asked to open.
final _opened = <Uri>[];

Future<VendorTestApp> _pump(WidgetTester tester, {void Function(FakePoolrApi api, FakeAuthRepository auth)? setUp}) {
  _opened.clear();
  return pumpVendorApp(
    tester,
    location: Routes.settings,
    size: _board,
    setUp: setUp,
    overrides: [stripeDashboardOpenerProvider.overrideWithValue((uri) async => _opened.add(uri))],
  );
}

Future<void> _openStep1(WidgetTester tester) async {
  await tester.tap(find.text('Change bank account'));
  await tester.pumpAndSettle();
}

Future<void> _openStep2(WidgetTester tester, {String typed = ''}) async {
  await _openStep1(tester);
  await tester.tap(find.text("I've changed it"));
  await tester.pumpAndSettle();
  if (typed.isNotEmpty) {
    await tester.enterText(_field, typed);
    await tester.pump();
  }
}

final _field = find.descendant(of: find.byType(BankChangeConfirmDialog), matching: find.byType(TextField));

TextField _fieldWidget(WidgetTester tester) => tester.widget<TextField>(_field);

bool _confirmEnabled(WidgetTester tester) =>
    tester
        .widget<InkWell>(
          find.ancestor(
            of: find.descendant(of: find.byType(BankChangeConfirmDialog), matching: find.text('Confirm')),
            matching: find.byType(InkWell),
          ),
        )
        .onTap !=
    null;

/// The approved pictures show the field without focus (no cursor, thin
/// border): take focus away before a golden.
Future<void> _blur(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(find.descendant(of: find.byType(BankChangeConfirmDialog), matching: find.text('Confirm')));
  await tester.pumpAndSettle();
}

void main() {
  group('the Change bank account link', () {
    testWidgets('shows for the owner, on the bank line', (tester) async {
      await _pump(tester);
      expect(find.textContaining('Barclays ••4471 · ', findRichText: true), findsOneWidget);
      expect(find.text('See payouts'), findsOneWidget);
      expect(find.text('Change bank account'), findsOneWidget);
      // Link order on the line: See payouts, then Change bank account.
      expect(
        tester.getTopLeft(find.text('See payouts')).dy,
        lessThan(tester.getTopLeft(find.text('Change bank account')).dy),
      );
      await expectScreen(tester, 'settings_wire_bank_change_link');
    });

    testWidgets('is hidden for finance', (tester) async {
      await _pump(tester, setUp: _as('finance'));
      expect(find.text('See payouts'), findsOneWidget);
      expect(find.text('Change bank account'), findsNothing);
    });

    testWidgets('is hidden for support', (tester) async {
      await _pump(tester, setUp: _as('support'));
      expect(find.text('Priya Shah'), findsOneWidget);
      expect(find.text('Change bank account'), findsNothing);
      expect(find.textContaining('Change bank account', findRichText: true), findsNothing);
    });
  });

  group('step 1: Stripe payouts page', () {
    testWidgets('shows the approved wording', (tester) async {
      await _pump(tester);
      await _openStep1(tester);
      expect(find.text('Change bank account'), findsNWidgets(2));
      expect(
        find.text('Change your bank account in your Stripe payouts page, then come back to confirm it.'),
        findsOneWidget,
      );
      expect(
        find.text('Payouts pause while Poolr checks the new account with your bank (Confirmation of Payee).'),
        findsOneWidget,
      );
      expect(find.text('Open my Stripe payouts page'), findsOneWidget);
      expect(find.text("I've changed it"), findsOneWidget);
      await expectScreen(tester, 'settings_wire_bank_change_stripe_step');
    });

    testWidgets('asks stripe-dashboard-link for the vendor and opens the Stripe link', (tester) async {
      final app = await _pump(tester);
      await _openStep1(tester);
      await tester.tap(find.text('Open my Stripe payouts page'));
      await tester.pumpAndSettle();
      expect(_invokes(app, 'stripe-dashboard-link'), [
        {'vendor_id': sampleVendorId},
      ]);
      expect(_opened, [Uri.parse('https://connect.stripe.com/express/sample')]);
      // Still on step 1, with no error.
      expect(find.byType(BankChangeStripeDialog), findsOneWidget);
      expect(find.text("We couldn't open Stripe. Please try again."), findsNothing);
    });

    for (final url in [
      'http://connect.stripe.com/express/sample',
      'https://evil.example/express/sample',
      'https://stripe.com.evil.example/express/sample',
      'https://notstripe.com/express/sample',
      'https://stripe.com@evil.example/',
      'https://user@connect.stripe.com/',
      'javascript:alert(1)',
      'connect.stripe.com/express/sample',
      'https://[not a url',
      '',
    ]) {
      testWidgets('refuses "$url"', (tester) async {
        await _pump(tester, setUp: (api, _) => api.onInvoke('stripe-dashboard-link', (_) => {'url': url}));
        await _openStep1(tester);
        await tester.tap(find.text('Open my Stripe payouts page'));
        await tester.pumpAndSettle();
        expect(_opened, isEmpty);
        expect(find.text("We couldn't open Stripe. Please try again."), findsOneWidget);
      });
    }

    testWidgets('an answer with no link opens nothing', (tester) async {
      await _pump(tester, setUp: (api, _) => api.onInvoke('stripe-dashboard-link', (_) => {'link': 'x'}));
      await _openStep1(tester);
      await tester.tap(find.text('Open my Stripe payouts page'));
      await tester.pumpAndSettle();
      expect(_opened, isEmpty);
      expect(find.text("We couldn't open Stripe. Please try again."), findsOneWidget);
    });

    test('only https on stripe.com or its subdomains is allowed', () {
      for (final ok in [
        'https://stripe.com/x',
        'https://connect.stripe.com/express/sample',
        'https://dashboard.stripe.com/settings/payouts',
        'https://CONNECT.Stripe.com/x',
      ]) {
        expect(stripeDashboardUrlAllowed(Uri.parse(ok)), isTrue, reason: ok);
      }
      for (final bad in [
        'http://stripe.com/x',
        'https://stripe.com.evil.example/x',
        'https://evilstripe.com/x',
        'https://stripe.co/x',
        'https://stripe.com@evil.example/x',
        'https://a:b@stripe.com/x',
        'ftp://stripe.com/x',
        'stripe.com',
      ]) {
        expect(stripeDashboardUrlAllowed(Uri.parse(bad)), isFalse, reason: bad);
      }
    });

    testWidgets('NOT_ALLOWED says only the owner can change it', (tester) async {
      await _pump(
        tester,
        setUp: (api, _) => api.onInvoke(
          'stripe-dashboard-link',
          (_) => throw const PoolrRpcException('NOT_ALLOWED', hint: 'raw server text', status: 403),
        ),
      );
      await _openStep1(tester);
      await tester.tap(find.text('Open my Stripe payouts page'));
      await tester.pumpAndSettle();
      expect(find.text('Only the owner can change the bank account.'), findsOneWidget);
      expect(find.textContaining('raw server text'), findsNothing);
      expect(_opened, isEmpty);
    });

    for (final (code, message) in [
      ('NO_STRIPE_ACCOUNT', 'Finish your Stripe ID check first.'),
      ('RATE_LIMITED', 'Too many tries for now. Please wait a little and try again.'),
    ]) {
      testWidgets('$code on opening Stripe says so plainly', (tester) async {
        await _pump(
          tester,
          setUp: (api, _) => api.onInvoke(
            'stripe-dashboard-link',
            (_) => throw PoolrRpcException(code, hint: 'raw server text', status: 409),
          ),
        );
        await _openStep1(tester);
        await tester.tap(find.text('Open my Stripe payouts page'));
        await tester.pumpAndSettle();
        expect(find.text(message), findsOneWidget);
        expect(find.textContaining('raw server text'), findsNothing);
        expect(_opened, isEmpty);
      });
    }

    testWidgets('any other failure says try again, never the server text', (tester) async {
      await _pump(
        tester,
        setUp: (api, _) => api.onInvoke(
          'stripe-dashboard-link',
          (_) => throw const PoolrRpcException('UNKNOWN', hint: 'raw server text', status: 500),
        ),
      );
      await _openStep1(tester);
      await tester.tap(find.text('Open my Stripe payouts page'));
      await tester.pumpAndSettle();
      expect(find.text("We couldn't open Stripe. Please try again."), findsOneWidget);
      expect(find.textContaining('raw server text'), findsNothing);
    });

    testWidgets('asks to confirm it is you first when the backend wants a recent sign-in', (tester) async {
      final app = await _pump(
        tester,
        setUp: (api, _) {
          var confirmed = false;
          api.onInvoke('stripe-dashboard-link', (_) {
            if (!confirmed) {
              confirmed = true;
              throw const ReauthRequiredException();
            }
            return {'url': 'https://connect.stripe.com/express/sample'};
          });
        },
      );
      await _openStep1(tester);
      await tester.tap(find.text('Open my Stripe payouts page'));
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmCodeDialog), findsOneWidget);
      expect(_opened, isEmpty);
      await tester.enterText(
        find.descendant(of: find.byType(ConfirmCodeDialog), matching: find.byType(TextField)),
        '123456',
      );
      await tester.pumpAndSettle();
      expect(_invokes(app, 'stripe-dashboard-link'), [
        for (var i = 0; i < 2; i++) {'vendor_id': sampleVendorId},
      ]);
      expect(_opened, [Uri.parse('https://connect.stripe.com/express/sample')]);
      expect(find.byType(BankChangeStripeDialog), findsOneWidget);
    });

    testWidgets('closing "Confirm it\'s you" on step 1 opens nothing and says nothing', (tester) async {
      await _pump(
        tester,
        setUp: (api, _) => api.onInvoke('stripe-dashboard-link', (_) => throw const ReauthRequiredException()),
      );
      await _openStep1(tester);
      await tester.tap(find.text('Open my Stripe payouts page'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(ConfirmCodeDialog), matching: find.bySemanticsLabel('Close')));
      await tester.pumpAndSettle();
      expect(find.byType(BankChangeStripeDialog), findsOneWidget);
      expect(_opened, isEmpty);
      expect(find.text("We couldn't open Stripe. Please try again."), findsNothing);
    });

    testWidgets("I've changed it closes step 1 and opens step 2", (tester) async {
      await _pump(tester);
      await _openStep2(tester);
      expect(find.byType(BankChangeStripeDialog), findsNothing);
      expect(find.byType(BankChangeConfirmDialog), findsOneWidget);
      expect(find.text('Confirm your new bank account'), findsOneWidget);
    });

    testWidgets('closing step 1 opens nothing else', (tester) async {
      await _pump(tester);
      await _openStep1(tester);
      await tester.tap(find.bySemanticsLabel('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(BankChangeStripeDialog), findsNothing);
      expect(find.byType(BankChangeConfirmDialog), findsNothing);
    });
  });

  group('step 2: confirm the new account number', () {
    testWidgets('the field is empty, digits only, 8 at most, with no suggestions or autofill', (tester) async {
      await _pump(tester);
      await _openStep2(tester);
      expect(
        find.text(
          'Type the account number you just added on Stripe. We check it is the account Stripe pays, then '
          'confirm it with your bank before your next payout.',
        ),
        findsOneWidget,
      );
      expect(find.text('Account number'), findsOneWidget);
      final field = _fieldWidget(tester);
      expect(field.controller!.text, isEmpty);
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.enableIMEPersonalizedLearning, isFalse);
      expect(field.autofillHints, isEmpty);
      expect(_confirmEnabled(tester), isFalse);

      await tester.enterText(_field, '12-34 ab5678901');
      await tester.pump();
      expect(_fieldWidget(tester).controller!.text, _number);
      expect(_confirmEnabled(tester), isTrue);

      await tester.enterText(_field, '1234567');
      await tester.pump();
      expect(_confirmEnabled(tester), isFalse);
    });

    testWidgets('golden: settings_wire_bank_change_confirm', (tester) async {
      await _pump(tester);
      await _openStep2(tester, typed: _number);
      await _blur(tester);
      await expectScreen(tester, 'settings_wire_bank_change_confirm');
    });

    testWidgets('Confirm sends the number with no bank token, clears it and shows the bank check', (tester) async {
      final app = await _pump(tester);
      await _openStep2(tester, typed: _number);
      final controller = _fieldWidget(tester).controller!;
      await tester.tap(find.descendant(of: find.byType(BankChangeConfirmDialog), matching: find.text('Confirm')));
      await tester.pump();
      // Cleared on success, while the dialog is still closing.
      expect(find.byType(BankChangeConfirmDialog), findsOneWidget);
      expect(controller.text, isEmpty);
      await tester.pumpAndSettle();

      expect(_invokes(app, 'vendor-bank-account'), [
        {'vendor_id': sampleVendorId, 'account_number': _number},
      ]);
      expect(_invokes(app, 'vendor-bank-account').single.containsKey('bank_token'), isFalse);
      expect(find.byType(BankChangeConfirmDialog), findsNothing);
      expect(find.text(_number), findsNothing);
      // Settings, the bank check and Payouts are read again.
      expect(app.api.calls.where((c) => c.$2 == 'vendor_settings'), hasLength(2));
      expect(app.api.calls.where((c) => c.$2 == 'vendor_bank_check_status'), hasLength(2));
      expect(find.text("Waiting for Poolr's bank check"), findsOneWidget);
      expect(find.textContaining('Barclays ••5678', findRichText: true), findsOneWidget);
    });

    testWidgets('asks to confirm it is you, then sends the same body again', (tester) async {
      final app = await _pump(
        tester,
        setUp: (api, _) {
          var confirmed = false;
          api.onInvoke('vendor-bank-account', (body) {
            if (!confirmed) {
              confirmed = true;
              throw const ReauthRequiredException();
            }
            return {'bank_name': 'Barclays', 'last4': '5678'};
          });
        },
      );
      await _openStep2(tester, typed: _number);
      await _confirm(tester);
      expect(find.byType(ConfirmCodeDialog), findsOneWidget);
      expect(app.auth.codesSentTo, ['tom@payflow.example.com']);
      await tester.enterText(
        find.descendant(of: find.byType(ConfirmCodeDialog), matching: find.byType(TextField)),
        '123456',
      );
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmCodeDialog), findsNothing);
      expect(find.byType(BankChangeConfirmDialog), findsNothing);
      expect(_invokes(app, 'vendor-bank-account'), [
        for (var i = 0; i < 2; i++) {'vendor_id': sampleVendorId, 'account_number': _number},
      ]);
    });

    testWidgets('closing "Confirm it\'s you" stays in the dialog with no error', (tester) async {
      final app = await _pump(
        tester,
        setUp: (api, _) => api.onInvoke('vendor-bank-account', (_) => throw const ReauthRequiredException()),
      );
      await _openStep2(tester, typed: _number);
      await _confirm(tester);
      await tester.tap(find.descendant(of: find.byType(ConfirmCodeDialog), matching: find.bySemanticsLabel('Close')));
      await tester.pumpAndSettle();
      expect(find.byType(ConfirmCodeDialog), findsNothing);
      expect(find.byType(BankChangeConfirmDialog), findsOneWidget);
      expect(_fieldWidget(tester).decoration!.errorText, isNull);
      expect(find.text(_number), findsOneWidget);
      expect(_confirmEnabled(tester), isTrue);
      expect(_invokes(app, 'vendor-bank-account'), hasLength(1));
    });

    for (final (code, message) in [
      (
        'NO_BANK_YET',
        "Stripe doesn't have your new bank account yet. Change it on your Stripe payouts page first, then come back.",
      ),
      ('INVALID_INPUT', "That isn't the account Stripe pays. Check the number on your Stripe payouts page."),
      ('RATE_LIMITED', "You've changed your bank details too many times today. Try again tomorrow."),
      ('NOT_ALLOWED', 'Only the owner can change the bank account.'),
      ('WRONG_STATE', "We couldn't confirm the bank account. Please try again."),
      ('UNKNOWN', "We couldn't confirm the bank account. Please try again."),
    ]) {
      testWidgets('$code shows under the field and keeps the number', (tester) async {
        await _pump(
          tester,
          setUp: (api, _) => api.onInvoke(
            'vendor-bank-account',
            (_) => throw PoolrRpcException(code, hint: 'raw server text', status: 400),
          ),
        );
        await _openStep2(tester, typed: _number);
        await _confirm(tester);
        expect(find.byType(BankChangeConfirmDialog), findsOneWidget);
        expect(_fieldWidget(tester).decoration!.errorText, message);
        expect(find.text(message), findsOneWidget);
        expect(find.textContaining('raw server text'), findsNothing);
        expect(find.text(_number), findsOneWidget);
        expect(_confirmEnabled(tester), isTrue);
        if (code == 'NO_BANK_YET' || code == 'INVALID_INPUT') await _blur(tester);
        if (code == 'NO_BANK_YET') await expectScreen(tester, 'settings_wire_bank_change_no_bank_yet');
        if (code == 'INVALID_INPUT') await expectScreen(tester, 'settings_wire_bank_change_wrong_account');

        // Typing again clears the refusal.
        await tester.enterText(_field, '1234567');
        await tester.pump();
        expect(_fieldWidget(tester).decoration!.errorText, isNull);
      });
    }

    testWidgets('closing the dialog clears the number', (tester) async {
      final app = await _pump(tester);
      await _openStep2(tester, typed: _number);
      final controller = _fieldWidget(tester).controller!;
      await tester.tap(
        find.descendant(of: find.byType(BankChangeConfirmDialog), matching: find.bySemanticsLabel('Close')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BankChangeConfirmDialog), findsNothing);
      expect(controller.text, isEmpty);
      expect(_invokes(app, 'vendor-bank-account'), isEmpty);
    });

    testWidgets('opening the dialog again starts empty', (tester) async {
      await _pump(
        tester,
        setUp: (api, _) =>
            api.onInvoke('vendor-bank-account', (_) => throw const PoolrRpcException('INVALID_INPUT', status: 400)),
      );
      await _openStep2(tester, typed: _number);
      await _confirm(tester);
      await tester.tap(
        find.descendant(of: find.byType(BankChangeConfirmDialog), matching: find.bySemanticsLabel('Close')),
      );
      await tester.pumpAndSettle();
      await _openStep2(tester);
      expect(_fieldWidget(tester).controller!.text, isEmpty);
      expect(_fieldWidget(tester).decoration!.errorText, isNull);
    });
  });
}
