import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/pools/feedback_providers.dart';

import '../helpers.dart';

/// Goldens for feedback on a vendor (no board yet) and its pool-page link.
void main() {
  testWidgets('feedback, new', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/pools/p_clearcall_1/feedback',
      overrides: [feedbackRepositoryProvider.overrideWithValue(MockFeedbackRepository())],
    );
    await expectScreen(tester, 'feedback_new');
  });

  testWidgets('feedback, prefilled', (tester) async {
    const saved = VendorFeedback(
      seatId: 's_clearcall',
      ratings: {'delivery': 4, 'value': 3, 'support': 5},
      comment: 'Calls come through fine. Setup took a week longer than they said.',
    );
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/pools/p_clearcall_1/feedback',
      overrides: [
        feedbackRepositoryProvider.overrideWithValue(MockFeedbackRepository(seed: [saved])),
      ],
    );
    await expectScreen(tester, 'feedback_prefilled');
  });

  testWidgets('pool page with the feedback row', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/pools/p_clearcall_1');
    final row = find.text('Give feedback on Clearcall');
    await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await expectScreen(tester, 'feedback_pool_row');
  });
}
