import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_admin/src/routes.dart';

import '../helpers.dart';

void main() {
  testWidgets('A3 inspection sign-off', (tester) async {
    await pumpAdminApp(tester, location: Routes.inspections);
    await expectScreen(tester, 'a3_inspection_signoff');
  });

  testWidgets('A3 sign off before ticking the three boxes', (tester) async {
    await pumpAdminApp(tester, location: Routes.inspections);
    await tester.tap(find.text('Sign off and send to vendor'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'a3_inspection_tick_all');
  });
}
