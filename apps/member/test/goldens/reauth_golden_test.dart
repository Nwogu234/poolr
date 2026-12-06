import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/common/confirm_its_you.dart';

import '../helpers.dart';

/// C5 "Confirm it's you": the O3 code screen with its own title and line.
void main() {
  testWidgets('C5 confirm it\'s you', (tester) async {
    await pumpMemberApp(tester, user: aisha);
    final el = find.byElementPredicate((e) => e is WidgetRef).evaluate().last;
    withReauth<void>(el, el as WidgetRef, () async => throw const ReauthRequiredException()).ignore();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '4829');
    await tester.pump(const Duration(seconds: 18));
    await expectScreen(tester, 'c5_confirm_its_you');
  });
}
