import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_member/src/features/money/add_card_providers.dart';
import 'package:poolr_member/src/features/money/card_element.dart';
import 'package:poolr_member/src/routes.dart';

import '../helpers.dart';

/// Golden for "Add a card", with the placeholder in place of Stripe's
/// native card element (it can't render in tests).
void main() {
  testWidgets('add a card', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.addCard,
      overrides: [cardElementProvider.overrideWithValue(const PlaceholderCardElement())],
    );
    await expectScreen(tester, 'add_card');
  });
}
