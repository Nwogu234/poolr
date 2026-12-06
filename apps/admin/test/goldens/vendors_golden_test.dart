import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_admin/src/routes.dart';

import '../helpers.dart';

void main() {
  testWidgets('A5 vendors and categories', (tester) async {
    await pumpAdminApp(tester, location: Routes.vendors);
    await expectScreen(tester, 'a5_vendors_categories');
  });
}
