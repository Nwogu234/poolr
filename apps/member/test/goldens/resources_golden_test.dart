import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// Goldens for the Resources feed (board 11).
void main() {
  testWidgets('11 resources', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/resources');
    await expectScreen(tester, '11_resources');
  });

  testWidgets('11 resources, scrolled to the end', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/resources');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await expectScreen(tester, '11_resources_end');
  });

  testWidgets('11 resources, after I am going (off-canvas)', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/resources');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text("I'm going"));
    await tester.pumpAndSettle();
    await expectScreen(tester, '11_resources_going');
  });
}
