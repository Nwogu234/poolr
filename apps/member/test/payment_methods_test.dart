import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/money/payment_methods_providers.dart';
import 'package:poolr_member/src/routes.dart';

import 'helpers.dart';

void main() {
  Future<(TestApp, MockPaymentMethodsRepository)> open(WidgetTester tester, {bool requireReauth = false}) async {
    final repo = MockPaymentMethodsRepository(requireReauth: requireReauth);
    final app = await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.paymentMethods,
      overrides: [paymentMethodsRepositoryProvider.overrideWithValue(repo)],
    );
    return (app, repo);
  }

  testWidgets('shows each card by brand and last 4, expiry, default and what it pays for', (tester) async {
    await open(tester);
    expect(find.text('Payment methods'), findsOneWidget);
    expect(find.text('Visa ·· 4242'), findsOneWidget);
    expect(find.text('Expires 08/28'), findsOneWidget);
    expect(find.text('Default'), findsOneWidget);
    expect(find.text('USED FOR'), findsOneWidget);
    expect(find.text('Shieldbox pool'), findsOneWidget);
    expect(find.text('£24/month'), findsOneWidget);
    expect(find.text('Clearcall pool'), findsOneWidget);
    expect(find.text('£38/month'), findsOneWidget);
    expect(find.text('Payflow pledge'), findsOneWidget);
    expect(find.text('Charged when it starts'), findsOneWidget);
    expect(find.text('Mastercard ·· 8810'), findsOneWidget);
    expect(find.text('Expires 02/27 · not used'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
  });

  testWidgets('Add a card opens the add card screen', (tester) async {
    final (app, _) = await open(tester);
    await tester.tap(find.text('Add a card'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.addCard);
  });

  testWidgets('removing an unused card confirms it is you, then removes it', (tester) async {
    final (_, repo) = await open(tester, requireReauth: true);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove card'));
    await tester.pumpAndSettle();
    await enterReauthCode(tester);
    expect(repo.requireReauth, isFalse, reason: 'the first try raised REAUTH_REQUIRED');
    expect(find.text('Mastercard ·· 8810'), findsNothing);
    expect(find.text('Visa ·· 4242'), findsOneWidget);
  });

  testWidgets('a card a pool still uses cannot be removed', (tester) async {
    const inUse = PaymentMethod(
      id: 'pm_1111',
      brand: 'mastercard',
      last4: '1111',
      expMonth: 1,
      expYear: 2029,
      usedFor: [CardUse(seatId: 's1', productName: 'Payflow', status: SeatStatus.pledged)],
    );
    final repo = MockPaymentMethodsRepository(cards: [PaymentMethodsSampleData.cards.first, inUse]);
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.paymentMethods,
      overrides: [paymentMethodsRepositoryProvider.overrideWithValue(repo)],
    );
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove card'));
    await tester.pumpAndSettle();
    expect(
      find.text("A card used by a live pool can't be removed until you move that pool to another card."),
      findsOneWidget,
    );
    expect(find.text('Mastercard ·· 1111'), findsOneWidget);
  });

  testWidgets('make default moves the default to that card', (tester) async {
    await open(tester);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make default'));
    await tester.pumpAndSettle();
    final mc = tester.getTopLeft(find.text('Mastercard ·· 8810')).dy;
    final visa = tester.getTopLeft(find.text('Visa ·· 4242')).dy;
    expect(mc, lessThan(visa), reason: 'the default card is listed first');
    expect(find.text('Default'), findsOneWidget);
  });

  testWidgets('never shows more than the last 4 digits', (tester) async {
    await open(tester);
    final digits = RegExp(r'\d{5,}');
    for (final t in tester.widgetList<Text>(find.byType(Text))) {
      expect(digits.hasMatch(t.data ?? ''), isFalse, reason: t.data);
    }
  });
}
