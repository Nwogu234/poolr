import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_vendor/src/features/pools/pools_data.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

const _draft = "Yes. Send us your Sage export and we'll do the import for you before 11 Dec. No charge.";
const _blockedMessage = "For your safety, comments can't include card or bank details.";

void main() {
  testWidgets('computer: the board as designed, with Pool 7 open', (tester) async {
    await pumpVendorApp(tester, location: Routes.pools);
    expect(find.text('Payflow Payroll: 9 pools, 38 businesses'), findsOneWidget);
    expect(find.text('Payflow Payroll · 9 pools'), findsOneWidget);
    expect(find.text('Payflow Pensions · 2 pools'), findsOneWidget);
    for (final chip in ['All 9', 'Need a reply 1', 'Forming 2', 'Renewing soon 1']) {
      expect(find.text(chip), findsOneWidget);
    }
    expect(find.text('Question waiting'), findsOneWidget);
    expect(find.text('Renewing in 14 days'), findsOneWidget);
    expect(find.text('Showing 6 of 9'), findsOneWidget);
    expect(find.text('Pool 7 · Leeds Salons · 4 of 5 · £34 each'), findsOneWidget);
    expect(find.text('1 more and everyone drops to £30'), findsOneWidget);
    expect(find.text(_draft), findsOneWidget);
    // The draft in the box is not posted yet, and members' questions are never pinnable.
    expect(find.text('Pin'), findsNothing);
    await expectScreen(tester, 'pools');
  });

  testWidgets('filters and product tabs narrow the table', (tester) async {
    await pumpVendorApp(tester, location: Routes.pools);
    await tester.tap(find.text('Forming 2'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bright Dental'), findsOneWidget);
    expect(find.textContaining('Manchester Gyms'), findsOneWidget);
    expect(find.textContaining('Harrogate Vets'), findsNothing);
    expect(find.text('Showing 2 of 2'), findsOneWidget);

    await tester.tap(find.text('Need a reply 1'));
    await tester.pumpAndSettle();
    expect(find.text('Question waiting'), findsOneWidget);
    expect(find.text('All good'), findsNothing);

    await tester.tap(find.text('Payflow Pensions · 2 pools'));
    await tester.pumpAndSettle();
    expect(find.text('Payflow Pensions: 2 pools, 7 businesses'), findsOneWidget);
    expect(find.text('All 2'), findsOneWidget);
    expect(find.textContaining('Leeds Dentists'), findsOneWidget);
    expect(find.textContaining('York Vets'), findsOneWidget);
  });

  testWidgets('Show all lists the 3 other pools', (tester) async {
    await pumpVendorApp(tester, location: Routes.pools);
    expect(find.textContaining('Bradford Opticians'), findsNothing);
    await tester.tap(find.text('Show all'));
    await tester.pumpAndSettle();
    expect(find.text('Showing 9 of 9'), findsOneWidget);
    expect(find.text('Show all'), findsNothing);
    for (final name in ['Bradford Opticians', 'Wakefield Florists', 'Hull Estate Agents']) {
      expect(find.textContaining(name), findsOneWidget);
    }
  });

  testWidgets('tapping a row opens that pool on the right', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.pools);
    await tester.tap(find.textContaining('Harrogate Vets'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.pool('pool-1'));
    expect(find.text('Pool 1 · Harrogate Vets · 5 of 5 · £30 each'), findsOneWidget);
    expect(find.text('Ripon Road Vets'), findsNothing); // inside a rich text
    expect(find.textContaining('Ripon Road Vets'), findsOneWidget);
    expect(find.text('No questions yet.'), findsOneWidget);
  });

  testWidgets('a reply with card or bank details is not sent', (tester) async {
    await pumpVendorApp(tester, location: Routes.pools);
    await tester.enterText(find.byType(TextField), 'Pay by card 4242 4242 4242 4242 and we start today.');
    await tester.tap(find.text('Reply to the pool'));
    await tester.pumpAndSettle();
    expect(find.text(_blockedMessage), findsOneWidget);
    expect(find.text('Pin'), findsNothing);
    expect(find.text('Question waiting'), findsOneWidget);
    await expectScreen(tester, 'pools_payment_blocked');

    await tester.enterText(find.byType(TextField), 'Thanks');
    await tester.pump();
    expect(find.text(_blockedMessage), findsNothing);
  });

  test('card and bank number patterns', () {
    expect(hasPaymentDetails('4242 4242 4242 4242'), isTrue);
    expect(hasPaymentDetails('card 4242-4242-4242-4242'), isTrue);
    expect(hasPaymentDetails('378282246310005'), isTrue);
    expect(hasPaymentDetails('sort code 12-34-56 account 12345678'), isTrue);
    expect(hasPaymentDetails('12345678, 12 34 56'), isTrue);
    expect(hasPaymentDetails('Call 0113 496 0000 before 11 Dec'), isFalse);
    expect(hasPaymentDetails('We can do it by 11 Dec 2026 for £34'), isFalse);
  });

  testWidgets('a sent reply shows in the thread with Pin, only on the vendor reply', (tester) async {
    await pumpVendorApp(tester, location: Routes.pools);
    await tester.tap(find.text('Reply to the pool'));
    await tester.pumpAndSettle();
    expect(find.text(_draft), findsOneWidget); // now in the thread, box empty
    expect(find.text('Pin'), findsOneWidget);
    expect(find.text('Need a reply 0'), findsOneWidget);
    expect(find.text('Question waiting'), findsNothing);
    await expectScreen(tester, 'pools_sent');

    await tester.tap(find.text('Pin'));
    await tester.pumpAndSettle();
    expect(find.text('Unpin'), findsOneWidget);
    await tester.tap(find.text('Unpin'));
    await tester.pumpAndSettle();
    expect(find.text('Pin'), findsOneWidget);
  });

  testWidgets('phone: the list fits without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.pools, size: phone);
    expect(tester.takeException(), isNull);
    expect(find.text('Payflow Payroll: 9 pools, 38 businesses'), findsOneWidget);
  });
}
