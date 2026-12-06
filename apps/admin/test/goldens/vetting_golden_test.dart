import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_admin/src/routes.dart';

import '../helpers.dart';

void main() {
  testWidgets('A2 vetting review', (tester) async {
    await pumpAdminApp(tester, location: Routes.vetting);
    await expectScreen(tester, 'a2_vetting_review');
  });
}
