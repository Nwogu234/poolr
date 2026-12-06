import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_admin/src/auth/staff_session.dart';
import 'package:poolr_admin/src/routes.dart';

import '../helpers.dart';

void main() {
  testWidgets('A4 dispute decision', (tester) async {
    // The second-approver card (`approval_queue`) is finance and admin
    // only, so the board is drawn as Sam with the finance role. Finance
    // sees the same side navigation as an inspector; only the role in the
    // "Signed in as" line differs.
    final samFinance = StaffSession(
      userId: sam.userId,
      email: sam.email,
      name: sam.name,
      role: StaffRole.finance,
      signedInAt: sam.signedInAt,
    );
    await pumpAdminApp(tester, location: Routes.disputes, staff: samFinance);
    await expectScreen(tester, 'a4_dispute_decision');
  });
}
