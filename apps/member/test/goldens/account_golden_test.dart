import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

/// Golden for Account and settings (12).
void main() {
  testWidgets('12 account', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/account');
    await expectScreen(tester, '12_account');
  });
}
