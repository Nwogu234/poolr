import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_admin/src/routes.dart';

import '../helpers.dart';

void main() {
  testWidgets('A2 vetting review', (tester) async {
    await pumpAdminApp(tester, location: Routes.vetting);
    await expectScreen(tester, 'a2_vetting_review');
  });

  // Not on the locked boards: the bank name check card an admin sees, with
  // the (invented) bank details shown for the check. Taller window so the
  // whole card shows.
  testWidgets('A2 bank name check', (tester) async {
    await pumpAdminApp(tester, location: Routes.vetting, staff: samAdmin, size: const Size(1440, 1500));
    await tester.tap(find.text('Show bank details to check'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'a2_bank_check');
  });
}
