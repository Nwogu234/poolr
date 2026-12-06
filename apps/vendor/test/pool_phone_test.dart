import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_vendor/src/features/pool_phone/pool_phone_data.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

const _blockedMessage = "For your safety, comments can't include card or bank details.";

void main() {
  final location = Routes.pool('pool-7');

  testWidgets('phone: shows the pool, the question and the drafted reply', (tester) async {
    await pumpVendorApp(tester, location: location, size: phone);
    expect(find.text('Pool 7 · Leeds Salons'), findsOneWidget);
    expect(find.text('Payflow Payroll · 4 of 5 · £34'), findsOneWidget);
    expect(find.textContaining('Glow Studio', findRichText: true), findsOneWidget);
    expect(find.textContaining('9 hrs ago', findRichText: true), findsOneWidget);
    expect(find.text('Can we import our old payroll from Sage before the first run?'), findsOneWidget);
    expect(find.text('Everyone in the pool sees your reply.'), findsOneWidget);
    expect(find.text(draftReply), findsOneWidget);
    expect(find.text('Saved reply: setup times'), findsOneWidget);
    expect(find.text('Dictate'), findsOneWidget);
    expect(find.text('Send reply'), findsOneWidget);
    expect(find.text('Pin'), findsNothing);
    await expectScreen(tester, 'pool_phone');
  });

  testWidgets('back goes to Pools', (tester) async {
    final app = await pumpVendorApp(tester, location: location, size: phone);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.pools);
  });

  testWidgets('saved reply drops its text into the box', (tester) async {
    await pumpVendorApp(tester, location: location, size: phone);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    await tester.tap(find.text('Saved reply: setup times'));
    await tester.pump();
    expect(find.text(setupTimesReply.body), findsOneWidget);
  });

  testWidgets('sending posts the reply in the thread with Pin, and Pin toggles', (tester) async {
    await pumpVendorApp(tester, location: location, size: phone);
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(find.text(draftReply), findsOneWidget); // now in the thread
    expect(find.textContaining('just now', findRichText: true), findsOneWidget);
    expect(find.text('Pin'), findsOneWidget); // only on the vendor's own reply
    await expectScreen(tester, 'pool_phone_sent');

    await tester.tap(find.text('Pin'));
    await tester.pump();
    expect(find.text('Unpin'), findsOneWidget);
    expect(find.textContaining('Pinned', findRichText: true), findsOneWidget);
  });

  testWidgets('card or bank details are not sent', (tester) async {
    await pumpVendorApp(tester, location: location, size: phone);
    await tester.enterText(find.byType(TextField), 'Pay us on 4242 4242 4242 4242 and we start today.');
    await tester.pump();
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(find.text(_blockedMessage), findsOneWidget);
    expect(find.text('Pin'), findsNothing);
    await expectScreen(tester, 'pool_phone_payment_blocked');

    await tester.enterText(find.byType(TextField), 'Happy to help.');
    await tester.pump();
    expect(find.text(_blockedMessage), findsNothing);
  });

  test('payment detail check', () {
    expect(hasPaymentDetails('4242 4242 4242 4242'), isTrue);
    expect(hasPaymentDetails('4242-4242-4242-4242'), isTrue);
    expect(hasPaymentDetails('card 4000056655665556123'), isTrue); // 19 digits
    expect(hasPaymentDetails('Sort code 12-34-56, account 12345678'), isTrue);
    expect(hasPaymentDetails('123456 12345678'), isTrue);
    expect(hasPaymentDetails(draftReply), isFalse);
    expect(hasPaymentDetails('Call 0113 496 0000'), isFalse); // 11 digits
    expect(hasPaymentDetails('Order 12345678 is on its way'), isFalse);
    expect(hasPaymentDetails('Setup by 11 Dec, 2 working days'), isFalse);
  });

  testWidgets('computer: the same address shows no overflow', (tester) async {
    await pumpVendorApp(tester, location: location, size: desktop);
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow phone: no overflow after sending a reply', (tester) async {
    await pumpVendorApp(tester, location: location, size: const Size(320, 640));
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
