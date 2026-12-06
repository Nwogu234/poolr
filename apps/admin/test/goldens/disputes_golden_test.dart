import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_admin/src/routes.dart';

import '../helpers.dart';

void main() {
  testWidgets('A4 dispute decision', (tester) async {
    await pumpAdminApp(tester, location: Routes.disputes);
    await expectScreen(tester, 'a4_dispute_decision');
  });
}
