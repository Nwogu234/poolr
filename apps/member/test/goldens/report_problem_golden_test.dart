import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';

import '../helpers.dart';

/// Goldens for "Report a problem", filled in as on the board.
void main() {
  Future<void> fillIn(WidgetTester tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/pools/p_shieldbox_2/problem');
    await tester.tap(find.text('Not as described'));
    await tester.enterText(find.byType(TextField), ReportProblemSamples.details);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Give me what was promised'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Give me what was promised'));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  testWidgets('report a problem', (tester) async {
    await fillIn(tester);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'report_problem');
  });

  testWidgets('report a problem, scrolled down with proof attached', (tester) async {
    await fillIn(tester);
    await tester.tap(find.text('Add screenshots or emails'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'report_problem_bottom');
  });

  testWidgets('report a problem, change pool', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/pools/p_shieldbox_2/problem');
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'report_problem_change');
  });
}
