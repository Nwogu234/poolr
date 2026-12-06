import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_member/src/routes.dart';

import '../helpers.dart';

/// Golden for the "Payment methods" board, and its off-canvas Edit sheet.
void main() {
  testWidgets('payment methods', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.paymentMethods);
    await expectScreen(tester, 'payment_methods');
  });

  testWidgets('payment methods edit sheet (off-canvas)', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.paymentMethods);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'payment_methods_edit');
  });
}
