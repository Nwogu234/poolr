import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

/// Golden for board "Next pool" (4c): Shieldbox Pool 3 is full.
void main() {
  testWidgets('next pool', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/deal/d_shieldbox/next');
    await expectScreen(tester, 'next_pool');
  });

  testWidgets('next pool, on the waiting list', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/deal/d_shieldbox/next');
    await tester.tap(find.text('Tell me if a seat frees up'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'next_pool_waiting');
  });
}
