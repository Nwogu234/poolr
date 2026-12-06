import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_member/src/features/pools/connect_pool_screen.dart';
import 'package:poolr_member/src/features/pools/pro_screen.dart';
import 'package:poolr_member/src/features/pools/share_sheet.dart';

import 'helpers.dart';

void main() {
  testWidgets('seat open: who is leaving, what happens to the price, share the seat', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/pools/p_shieldbox_2');
    expect(find.textContaining('Kettle & Co is leaving on 12 January.', findRichText: true), findsOneWidget);
    expect(find.textContaining('up to 3 months', findRichText: true), findsOneWidget);
    expect(find.textContaining('From 12 Apr, if still empty', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Share the open seat'));
    await tester.pumpAndSettle();
    expect(find.byType(ShareSheet), findsOneWidget);
  });

  testWidgets('leaving: give notice charges the last month and returns to the pool', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: '/pools/p_shieldbox_2/leave');
    expect(find.text('Share my seat'), findsOneWidget);
    await tester.tap(find.textContaining("Give 30 days' notice", findRichText: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Give notice and pay £40'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/pools/p_shieldbox_2');
    expect(find.text('Notice given. You leave on 12 January.'), findsOneWidget);
  });

  testWidgets('start a pool: suggestions, then a vendor not on Poolr needs Pro for a Connect pool', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: '/pools');
    await tester.tap(find.text('Start a pool'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'We need payroll for 8 staff');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Payflow · £38/month'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Tallyroll');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text("Tallyroll isn't a Poolr vendor yet. You have two options:"), findsOneWidget);
    await tester.tap(find.text('Start a Connect pool').last);
    await tester.pumpAndSettle();
    expect(find.byType(ProScreen), findsOneWidget);
    expect(app.router.state.uri.path, '/pro');
  });

  testWidgets('a Connect pool: join for free, then ask Poolr to invite the vendor', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/connect/c_tallyroll');
    expect(find.byType(ConnectPoolScreen), findsOneWidget);
    expect(find.textContaining('Arranged outside Poolr. Not protected.', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Join for free'));
    await tester.pumpAndSettle();
    expect(find.text('Join for free'), findsNothing);
    expect(find.text('Bright Dental Ltd · you'), findsOneWidget);
    await tester.tap(find.text('Invite Tallyroll to Poolr'));
    await tester.pumpAndSettle();
    expect(find.text("You've asked. Poolr will email Tallyroll."), findsOneWidget);
  });
}
