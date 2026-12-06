import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/money/add_card_providers.dart';
import 'package:poolr_member/src/features/money/card_element.dart';
import 'package:poolr_member/src/routes.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'helpers.dart';

/// Stands in for Stripe's card element. It never holds card details: like
/// the real element, the screen only learns whether the entry is complete.
class FakeCardElement extends PlaceholderCardElement {
  FakeCardElement({this.complete = true, this.error});

  final bool complete;
  final CardElementException? error;
  final cardCalls = <(String, CardBilling)>[];
  final walletCalls = <(CardWallet, String)>[];

  @override
  Widget field({required ValueChanged<bool> onComplete}) =>
      complete ? super.field(onComplete: onComplete) : const SizedBox(height: 120);

  @override
  Future<void> confirmCard({required String clientSecret, required CardBilling billing}) async {
    cardCalls.add((clientSecret, billing));
    if (error != null) throw error!;
  }

  @override
  Future<void> confirmWallet(CardWallet wallet, {required String clientSecret}) async {
    walletCalls.add((wallet, clientSecret));
    if (error != null) throw error!;
  }
}

void main() {
  Future<(TestApp, MockCardSetupRepository, FakeCardElement)> open(
    WidgetTester tester, {
    FakeCardElement? element,
    bool reauthFirst = false,
  }) async {
    final repo = MockCardSetupRepository(reauthFirst: reauthFirst);
    final fake = element ?? FakeCardElement();
    final app = await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.addCard,
      overrides: [cardSetupRepositoryProvider.overrideWithValue(repo), cardElementProvider.overrideWithValue(fake)],
    );
    return (app, repo, fake);
  }

  String location(TestApp app) => app.router.routerDelegate.currentConfiguration.uri.path;

  testWidgets('shows the board, with no fields of ours for the card itself', (tester) async {
    await open(tester);
    for (final text in [
      'Add a card',
      'Apple Pay',
      'Google Pay',
      'or enter card details',
      'Card number',
      'Expiry',
      'Security code',
      'Name on card',
      'Billing postcode',
      'Make this my default card',
      'New pools will use it. Live pools stay on their card.',
      'Save card',
      "We'll check the card with a £0 hold. Nothing is charged.",
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // Only name and postcode are our own inputs; the card is Stripe's.
    expect(find.byType(TextField), findsNWidgets(2));
  });

  testWidgets('Save card starts a SetupIntent and confirms it with the card element', (tester) async {
    final (app, repo, fake) = await open(tester);
    await tester.enterText(find.byType(TextField).at(0), 'Aisha Okafor');
    await tester.enterText(find.byType(TextField).at(1), 'LS1 4AP');
    await tester.tap(find.text('Save card'));
    await tester.pumpAndSettle();

    expect(repo.calls, [('b_bright', true)]);
    expect(fake.cardCalls, hasLength(1));
    final (secret, billing) = fake.cardCalls.single;
    expect(secret, MockCardSetupRepository.sample.clientSecret);
    expect((billing.name, billing.postcode), ('Aisha Okafor', 'LS1 4AP'));
    expect(location(app), Routes.paymentMethods);
  });

  testWidgets('turning off default is sent with the SetupIntent', (tester) async {
    final (_, repo, _) = await open(tester);
    await tester.tap(find.byType(PoolrSwitch));
    await tester.pump();
    await tester.tap(find.text('Save card'));
    await tester.pumpAndSettle();
    expect(repo.calls, [('b_bright', false)]);
  });

  testWidgets('REAUTH_REQUIRED goes through Confirm it\'s you, then retries', (tester) async {
    // While the confirm step is a placeholder it confirms straight away.
    final (app, repo, fake) = await open(tester, reauthFirst: true);
    await tester.tap(find.text('Save card'));
    await tester.pumpAndSettle();
    expect(repo.calls, hasLength(2));
    expect(fake.cardCalls, hasLength(1));
    expect(location(app), Routes.paymentMethods);
  });

  testWidgets('Apple Pay confirms the SetupIntent with the wallet', (tester) async {
    final (_, repo, fake) = await open(tester);
    await tester.tap(find.text('Apple Pay'));
    await tester.pumpAndSettle();
    expect(fake.walletCalls, [(CardWallet.applePay, MockCardSetupRepository.sample.clientSecret)]);
    expect(fake.cardCalls, isEmpty);
    expect(repo.calls, hasLength(1));
  });

  testWidgets('a Stripe error is shown and the screen stays', (tester) async {
    final (app, _, _) = await open(
      tester,
      element: FakeCardElement(error: const CardElementException(message: 'Your card was declined.')),
    );
    await tester.tap(find.text('Save card'));
    await tester.pumpAndSettle();
    expect(find.text('Your card was declined.'), findsOneWidget);
    expect(location(app), Routes.addCard);
  });

  testWidgets('closing Apple Pay is not an error', (tester) async {
    final (app, _, _) = await open(tester, element: FakeCardElement(error: const CardElementException(canceled: true)));
    await tester.tap(find.text('Apple Pay'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(location(app), Routes.addCard);
  });

  testWidgets('Save card waits until the card element is complete', (tester) async {
    final (_, repo, _) = await open(tester, element: FakeCardElement(complete: false));
    await tester.tap(find.text('Save card'));
    await tester.pumpAndSettle();
    expect(repo.calls, isEmpty);
  });

  testWidgets('close goes back to payment methods', (tester) async {
    final (app, _, _) = await open(tester);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(location(app), Routes.paymentMethods);
  });
}
