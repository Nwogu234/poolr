import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/routes.dart';

import '../helpers.dart';

void main() {
  testWidgets('A7 rules and countries', (tester) async {
    await pumpAdminApp(tester, location: Routes.rules, staff: samAdmin, size: const Size(1440, 1900));
    await expectScreen(tester, 'a7_rules_countries');
  });
}
