import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

/// Goldens for joining and the pool boards.
void main() {
  Future<void> shot(WidgetTester tester, String location, String name) async {
    await pumpMemberApp(tester, user: aisha, location: location);
    await expectScreen(tester, name);
  }

  testWidgets('6 pledge sheet', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/deal/d_payflow');
    await tester.tap(find.text('Join the pool'));
    await tester.pumpAndSettle();
    await expectScreen(tester, '06_pledge');
  });

  testWidgets('7 you are in', (tester) => shot(tester, '/pools/p_payflow_1/joined', '07_joined'));
  testWidgets('8 my pools', (tester) => shot(tester, '/pools', '08_my_pools'));
  testWidgets('9 pool page', (tester) => shot(tester, '/pools/p_payflow_1', '09_pool'));
  testWidgets('9f comments', (tester) => shot(tester, '/pools/p_payflow_1/comments', '09f_comments'));

  testWidgets('9b share sheet', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/pools/p_payflow_1');
    await tester.tap(find.text('Invite a business'));
    await tester.pumpAndSettle();
    await expectScreen(tester, '09b_share');
  });
}
