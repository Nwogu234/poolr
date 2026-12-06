import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/auth/staff_session.dart';

import '../helpers.dart';

void main() {
  testWidgets('staff sign-in', (tester) async {
    await pumpAdminApp(tester, staff: null);
    await expectScreen(tester, 'auth_sign_in');
  });

  testWidgets('staff sign-in, email code step', (tester) async {
    await pumpAdminApp(tester, staff: null);
    await tester.enterText(find.widgetWithText(TextField, 'Work email'), 'sam@poolr.co.uk');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'correct horse');
    await tester.tap(find.text('Sign in').last);
    await tester.pumpAndSettle();
    await expectScreen(tester, 'auth_code');
  });

  testWidgets('no access', (tester) async {
    await pumpAdminApp(
      tester,
      staff: StaffSession(userId: 'u_x', email: 'x@example.com', name: 'X', role: null, signedInAt: boardTime),
    );
    await expectScreen(tester, 'auth_no_access');
  });
}
