import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_member/src/routes.dart';

import '../helpers.dart';

/// Goldens for Privacy and security.
void main() {
  testWidgets('privacy and security', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.privacy);
    await expectScreen(tester, 'privacy');
  });

  // Off-canvas: no board for the device list yet.
  testWidgets('signed-in devices sheet', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.privacy);
    await tester.tap(find.text('Signed-in devices'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'privacy_devices');
  });
}
