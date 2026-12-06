import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  testWidgets('A1 risk queue', (tester) async {
    await pumpAdminApp(tester);
    await expectScreen(tester, 'a1_risk_queue');
  });
}
