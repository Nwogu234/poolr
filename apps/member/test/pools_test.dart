import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_member/src/features/pools/comments_screen.dart';
import 'package:poolr_member/src/features/pools/joined_screen.dart';
import 'package:poolr_member/src/features/pools/my_pools_screen.dart';
import 'package:poolr_member/src/features/pools/pool_screen.dart';

import 'helpers.dart';

void main() {
  testWidgets('joining from a deal: pledge sheet, then You\'re in, then the pool', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/deal/d_ledgerly');
    await tester.tap(find.text('Join the pool'));
    await tester.pumpAndSettle();
    expect(find.text('Joining the Ledgerly pool as'), findsOneWidget);
    expect(find.text('Bright Dental Ltd · 09876543'), findsOneWidget);
    await tester.tap(find.text('Join the pool, pay nothing today'));
    await tester.pumpAndSettle();
    expect(find.byType(JoinedScreen), findsOneWidget);
    expect(find.text("You're in"), findsOneWidget);
    await tester.tap(find.text('Go to my pool'));
    await tester.pumpAndSettle();
    expect(find.byType(PoolScreen), findsOneWidget);
    expect(find.text('Ledgerly pool'), findsOneWidget);
  });

  testWidgets('My Pools groups pools and opens one', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/pools');
    expect(find.byType(MyPoolsScreen), findsOneWidget);
    expect(find.text('NEEDS YOU'), findsOneWidget);
    expect(find.text('LIVE POOLS'), findsOneWidget);
    expect(find.text('FINISHED'), findsOneWidget);
    expect(find.text('2 of 3 · 1 more to start'), findsOneWidget);
    expect(find.text('£38/month · 5 businesses · full'), findsOneWidget);
    await tester.tap(find.text('Payflow'));
    await tester.pumpAndSettle();
    expect(find.byType(PoolScreen), findsOneWidget);
  });

  testWidgets('cancelling a pledge asks first, then removes the pool', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: '/pools/p_payflow_1');
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel my pledge'));
    await tester.pumpAndSettle();
    expect(find.text('Cancel your pledge?'), findsOneWidget);
    await tester.tap(find.text('Cancel my pledge').last);
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/pools');
    expect(find.text('Payflow'), findsNothing);
  });

  testWidgets('a comment with card numbers is refused with the safety message', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/pools/p_payflow_1/comments');
    expect(find.byType(CommentsScreen), findsOneWidget);
    expect(find.textContaining('Waiting for Payflow'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'My card is 4242 4242 4242 4242');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text("For your safety, comments can't include card or bank details."), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Thanks all, see you in the pool');
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    // The new comment is the newest, so it is last in the thread: scroll to it
    // (whether it is on screen without scrolling depends on today's date).
    await tester.scrollUntilVisible(
      find.text('Thanks all, see you in the pool'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Thanks all, see you in the pool'), findsOneWidget);
    expect(find.text("For your safety, comments can't include card or bank details."), findsNothing);
  });

  testWidgets('after a pool ends, its comments are history with no composer', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/pools/p_brightdesk_1/comments');
    expect(find.byType(CommentsScreen), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Reply'), findsNothing);
  });

  testWidgets('the share sheet invites by email', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/pools/p_payflow_1');
    await tester.tap(find.text('Invite a business'));
    await tester.pumpAndSettle();
    expect(find.text('Invite businesses'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'sam@example.com');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Invite sent to sam@example.com'), findsOneWidget);
  });
}
