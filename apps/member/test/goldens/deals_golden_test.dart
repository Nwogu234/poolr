import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

/// Goldens for the deal, vendor, report and inbox boards.
void main() {
  Future<void> shot(WidgetTester tester, String location, String name) async {
    await pumpMemberApp(tester, user: aisha, location: location);
    await expectScreen(tester, name);
  }

  testWidgets('2b inbox', (tester) => shot(tester, '/inbox', '02b_inbox'));
  testWidgets('3 deal page', (tester) => shot(tester, '/deal/d_payflow', '03_deal'));
  testWidgets('3 lifetime deal', (tester) => shot(tester, '/deal/d_tidybooks', '03_lifetime'));
  testWidgets('4 vendor profile', (tester) => shot(tester, '/vendor/v_payflow', '04_vendor'));
  testWidgets('4b new vendor profile', (tester) => shot(tester, '/vendor/v_clearcall', '04b_vendor_new'));
  testWidgets('4c next pool', (tester) => shot(tester, '/deal/d_shieldbox', '04c_next_pool'));
  testWidgets('5 inspection report', (tester) => shot(tester, '/vendor/v_payflow/report', '05_report'));
}
