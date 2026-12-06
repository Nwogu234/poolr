import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_member/src/routes.dart';

import '../helpers.dart';

/// Goldens for Payments and VAT invoices.
void main() {
  testWidgets('billing', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.billing);
    await expectScreen(tester, 'billing');
  });

  testWidgets('billing, scrolled to invoice details', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.billing);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'billing_details');
  });

  testWidgets('billing, change invoice email', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.billing);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change').first);
    await tester.pumpAndSettle();
    await expectScreen(tester, 'billing_change_email');
  });

  testWidgets('billing, invoice not available yet', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.billing);
    await tester.tap(find.text('Invoice').first);
    await tester.pumpAndSettle();
    await expectScreen(tester, 'billing_invoice_snackbar');
  });
}
