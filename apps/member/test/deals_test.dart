import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_member/src/features/deals/deal_screen.dart';
import 'package:poolr_member/src/features/deals/report_screen.dart';
import 'package:poolr_member/src/features/deals/vendor_screen.dart';
import 'package:poolr_member/src/features/inbox/inbox_screen.dart';
import 'package:poolr_member/src/features/pools/next_pool_screen.dart';

import 'helpers.dart';

void main() {
  testWidgets('a deal card opens the deal page, then the vendor and the report', (tester) async {
    await pumpMemberApp(tester, user: aisha);
    await tester.tap(find.text('Payflow'));
    await tester.pumpAndSettle();
    expect(find.byType(DealView), findsOneWidget);
    expect(find.textContaining('save £204 a year', findRichText: true), findsOneWidget);
    expect(find.text('1 joined · 2 more to unlock £38'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Read the full report'), 200);
    // Clear the pinned bottom bar.
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read the full report'));
    await tester.pumpAndSettle();
    expect(find.byType(VendorScreen), findsOneWidget);
    expect(find.text('Payflow Ltd'), findsOneWidget);

    await tester.tap(find.text('Read the full inspection report'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportScreen), findsOneWidget);
    expect(find.text('Good · 74/100'), findsOneWidget);
  });

  testWidgets('a lifetime deal shows the exact promise and when it closes', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/deal/d_tidybooks');
    expect(find.byType(LifetimeDealView), findsOneWidget);
    expect(find.textContaining('pays for itself in 17 months'), findsOneWidget);
    expect(find.textContaining('Closes in 6 days if not started'), findsOneWidget);
    expect(find.text('Charged £290 once, only when the 3rd business joins.'), findsOneWidget);
  });

  testWidgets('a full pool offers the next pool', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/deal/d_shieldbox');
    expect(find.byType(NextPoolPage), findsOneWidget);
    expect(find.text('Join Pool 4 for free'), findsOneWidget);
  });

  testWidgets('a vetted vendor shows when its first inspection is due', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/vendor/v_clearcall');
    expect(find.textContaining('due in March 2027'), findsOneWidget);
    expect(find.text('First inspection · due March 2027'), findsOneWidget);
  });

  testWidgets('the bell opens the inbox, grouped by when', (tester) async {
    await pumpMemberApp(tester, user: aisha);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.byType(InboxScreen), findsOneWidget);
    expect(find.text('NEEDS YOU'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('THIS WEEK'), findsOneWidget);
    expect(find.text('1 more and it starts · 2 hrs ago'), findsOneWidget);
  });
}
