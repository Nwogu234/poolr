import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';
import 'package:poolr_vendor/src/features/deal/deal_screen.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('shows the Payflow deal as on the board', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    expect(find.byType(DealScreen), findsOneWidget);
    expect(find.text('Your Payflow deal'), findsOneWidget);
    expect(find.text('£55'), findsOneWidget);
    expect(find.text('£38'), findsOneWidget); // field
    expect(find.textContaining('£38 /month, all in', findRichText: true), findsOneWidget);
    expect(find.text('3 businesses join'), findsOneWidget);
    expect(find.text('A full pool of 5 at £30, for 12 months:'), findsOneWidget);
    expect(find.text('£1,800'), findsOneWidget);
    expect(find.text('−£180'), findsOneWidget);
    expect(find.text('£1,620'), findsOneWidget);
    expect(find.textContaining('save 31%', findRichText: true), findsOneWidget);
    expect(find.textContaining('£650 over 2 years', findRichText: true), findsOneWidget);
  });

  testWidgets('golden: deal', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await expectScreen(tester, 'deal');
  });

  testWidgets('pool size and preview switchers work', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await tester.tap(find.bySemanticsLabel('Pool starts when 4 businesses have joined'));
    await tester.pump();
    expect(find.text('4 businesses join'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Preview with 5 businesses in the pool'));
    await tester.pump();
    expect(find.text('£30'), findsOneWidget); // field
    expect(find.textContaining('£30 /month, all in', findRichText: true), findsOneWidget);
    expect(find.textContaining('save 45%', findRichText: true), findsOneWidget);
  });

  testWidgets('earnings follow the 5 business price', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await tester.enterText(find.bySemanticsLabel('5 businesses'), '£25');
    await tester.pump();
    expect(find.text('A full pool of 5 at £25, for 12 months:'), findsOneWidget);
    expect(find.text('£1,500'), findsOneWidget);
    expect(find.text('−£150'), findsOneWidget);
    expect(find.text('£1,350'), findsOneWidget);
  });

  testWidgets('a bigger pool cannot cost more than a smaller one', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await tester.enterText(find.bySemanticsLabel('4 businesses'), '£40');
    await tester.pump();
    expect(
      find.text(
        "Prices can only go down as a pool grows. The 4 businesses price can't be higher than the 3 businesses price.",
      ),
      findsOneWidget,
    );
    expect(tester.widget<PoolrButton>(find.byType(PoolrButton)).onPressed, isNull);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await expectScreen(tester, 'deal_price_error');

    await tester.enterText(find.bySemanticsLabel('4 businesses'), '£36');
    await tester.pump();
    expect(find.textContaining('Prices can only go down as a pool grows. The'), findsNothing);
    expect(tester.widget<PoolrButton>(find.byType(PoolrButton)).onPressed, isNotNull);
  });

  testWidgets('save changes marks the deal saved until the next change', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await tester.tap(find.text('Save changes'));
    await tester.pump();
    expect(tester.widget<PoolrButton>(find.byType(PoolrButton)).onPressed, isNull);
    await tester.tap(find.bySemanticsLabel('Pool starts when 2 businesses have joined'));
    await tester.pump();
    expect(tester.widget<PoolrButton>(find.byType(PoolrButton)).onPressed, isNotNull);
  });

  testWidgets('+ Add adds an included item', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal);
    await tester.tap(find.bySemanticsLabel('Add something included'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'Year-end reports');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Year-end reports'), findsOneWidget);
    expect(find.text('+ Add'), findsOneWidget);
  });

  testWidgets('fits a phone without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.deal, size: phone);
    expect(find.text('Your Payflow deal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
