import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_vendor/src/features/settings/confirm_code_dialog.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

/// Board V8 is taller than the other computer boards.
const settingsBoard = Size(1440, 1240);

bool _checked(WidgetTester tester, String label) =>
    tester
        .widget<Semantics>(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label))
        .properties
        .checked ==
    true;

void main() {
  testWidgets('shows the business, countries, team, notifications and bank', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);

    expect(find.text('Payflow Ltd'), findsWidgets);
    expect(
      find.text('Payflow Ltd · Company no. 12345678\n12 Wellington St, Leeds LS1 4DL\nVAT GB 123 4567 89'),
      findsOneWidget,
    );
    expect(find.text("Where you're registered, and where you sell"), findsOneWidget);
    expect(find.text('Payflow Payroll'), findsOneWidget);
    expect(find.text('On-site payroll setup'), findsOneWidget);
    expect(find.text('Edit'), findsNWidgets(3));
    expect(find.text('Priya Shah'), findsOneWidget);
    expect(find.text('Payouts, invoices'), findsOneWidget);
    expect(find.text('+ Invite someone'), findsOneWidget);
    expect(find.text('Leaving Poolr'), findsOneWidget);
    // Only the last four digits of the bank account.
    expect(find.textContaining('Barclays ••4471', findRichText: true), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d{6,}\s*$'), findRichText: true), findsNothing);
  });

  testWidgets('notification boxes toggle, but disputes always notify', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);

    expect(_checked(tester, 'Payout sent'), isFalse);
    await tester.tap(find.text('Payout sent'));
    await tester.pump();
    expect(_checked(tester, 'Payout sent'), isTrue);

    await tester.tap(find.text('New question in a pool'));
    await tester.pump();
    expect(_checked(tester, 'New question in a pool'), isFalse);

    await tester.tap(find.text('Dispute opened'));
    await tester.pump();
    expect(_checked(tester, 'Dispute opened'), isTrue);
  });

  testWidgets('See payouts goes to Payouts', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    await tester.tap(find.text('See payouts'));
    await tester.pumpAndSettle();
    expect(app.router.routeInformationProvider.value.uri.path, Routes.payouts);
  });

  testWidgets('Invite someone asks to confirm it is you first', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    await tester.tap(find.text('+ Invite someone'));
    await tester.pumpAndSettle();

    expect(find.byType(ConfirmCodeDialog), findsOneWidget);
    expect(find.text("Confirm it's you"), findsOneWidget);
    expect(
      find.text("We've sent a code to tom@payflow.co.uk to confirm this change.", findRichText: true),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), '12345');
    await tester.pump();
    expect(find.byType(ConfirmCodeDialog), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmCodeDialog), findsNothing);
  });

  testWidgets('the confirm step can be closed', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    await tester.tap(find.text('+ Invite someone'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmCodeDialog), findsNothing);
  });

  testWidgets('golden: settings', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    await expectScreen(tester, 'settings');
  });

  testWidgets('golden: settings_confirm', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    await tester.tap(find.text('+ Invite someone'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'settings_confirm');
  });

  testWidgets('golden: settings_phone (More tab)', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: phone);
    expect(tester.takeException(), isNull);
    await expectScreen(tester, 'settings_phone');
  });

  testWidgets('desktop size has no overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: desktop);
    expect(tester.takeException(), isNull);
  });
}
