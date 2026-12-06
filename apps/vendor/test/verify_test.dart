import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
}
