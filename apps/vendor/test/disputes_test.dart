import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('shows the open dispute, its timeline, the record and closed cases', (tester) async {
    await pumpVendorApp(tester, location: Routes.disputes);

    expect(find.text('1 open dispute'), findsOneWidget);
    expect(find.text('York Cafés pool · Bean There Ltd'), findsOneWidget);
    expect(find.text('"Charged for 6 payslips, our plan covers 5"'), findsOneWidget);
    expect(find.text('Reply by Wed 10 Dec'), findsOneWidget);
    expect(find.text('3 Dec · Bean There Ltd'), findsOneWidget);
    expect(find.text('3 Dec · Poolr'), findsOneWidget);
    expect(find.text('invoice-nov.pdf'), findsOneWidget);
    expect(find.text('Refund £4 and close it'), findsOneWidget);
    expect(find.text('Explain and offer something else'), findsOneWidget);
    expect(find.text('Ask Poolr to decide'), findsOneWidget);
    expect(find.text('1 day'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
    expect(find.text('Strikes expire after 12 clean months.'), findsOneWidget);
    expect(find.textContaining('Wrong VAT rate', findRichText: true), findsOneWidget);
  });

  testWidgets('the response options are one choice, and sending locks the response', (tester) async {
    await pumpVendorApp(tester, location: Routes.disputes);

    bool checked(String title) => tester
        .widget<Semantics>(
          find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('$title.')),
        )
        .properties
        .checked!;

    expect(checked('Refund £4 and close it'), isTrue);
    expect(checked('Ask Poolr to decide'), isFalse);

    await tester.tap(find.text('Ask Poolr to decide'));
    await tester.pump();
    expect(checked('Ask Poolr to decide'), isTrue);
    expect(checked('Refund £4 and close it'), isFalse);

    await tester.tap(find.text('Refund £4 and close it'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'Refunded today.');
    await tester.tap(find.text('Send response'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.readOnly, isTrue);
    expect(field.controller!.text, 'Refunded today.');
    // Options no longer change after sending.
    await tester.tap(find.text('Ask Poolr to decide'));
    await tester.pump();
    expect(checked('Refund £4 and close it'), isTrue);
  });

  testWidgets('golden: computer board', (tester) async {
    await pumpVendorApp(tester, location: Routes.disputes);
    await expectScreen(tester, 'disputes');
  });

  testWidgets('golden: after Send response', (tester) async {
    await pumpVendorApp(tester, location: Routes.disputes);
    await tester.tap(find.text('Send response'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'disputes_sent');
  });

  testWidgets('phone: renders without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.disputes, size: phone);
    expect(find.text('1 open dispute'), findsOneWidget);
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
