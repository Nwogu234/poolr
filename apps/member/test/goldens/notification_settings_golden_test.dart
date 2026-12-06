import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_member/src/routes.dart';

import '../helpers.dart';

/// Golden for the Notifications settings board.
void main() {
  testWidgets('notifications settings', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.notificationSettings);
    await expectScreen(tester, 'notification_settings');
  });
}
