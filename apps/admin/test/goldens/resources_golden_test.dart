import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_admin/src/routes.dart';

import '../helpers.dart';

void main() {
  testWidgets('A6 resources feed', (tester) async {
    await pumpAdminApp(tester, location: Routes.resources);
    await expectScreen(tester, 'a6_resources_feed');
  });

  testWidgets('A6 ask a question dialog', (tester) async {
    await pumpAdminApp(tester, location: Routes.resources);
    await tester.tap(find.bySemanticsLabel('Ask a question'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'a6_resources_ask');
  });

  testWidgets('A6 nothing left to check', (tester) async {
    await pumpAdminApp(tester, location: Routes.resources);
    await tester.tap(find.bySemanticsLabel('Reject').last);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Reject'));
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'a6_resources_empty');
  });
}
