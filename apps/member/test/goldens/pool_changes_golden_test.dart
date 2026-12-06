import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

/// Goldens for seat open, leaving, starting a pool, Connect pools and Pro.
void main() {
  Future<void> shot(WidgetTester tester, String location, String name) async {
    await pumpMemberApp(tester, user: aisha, location: location);
    await expectScreen(tester, name);
  }

  testWidgets('9d seat open', (tester) => shot(tester, '/pools/p_shieldbox_2', '09d_seat_open'));
  testWidgets('9e leave pool', (tester) => shot(tester, '/pools/p_shieldbox_2/leave', '09e_leave'));

  testWidgets('10 start a pool', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/start');
    await tester.enterText(find.byType(TextField).first, 'We need payroll for 8 staff, ideally under £40 a month.');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Tallyroll');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await expectScreen(tester, '10_start');
  });

  testWidgets('connect pool', (tester) => shot(tester, '/connect/c_tallyroll', '10b_connect_pool'));
  testWidgets('pro', (tester) => shot(tester, '/pro', '10c_pro'));
}
